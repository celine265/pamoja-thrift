import { onRequest } from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import * as admin from "firebase-admin";

admin.initializeApp();

const db = admin.firestore();

type SafaricomTokenResponse = {
  access_token?: string;
};

type MpesaCallbackBody = {
  Body?: {
    stkCallback?: {
      ResultCode: number;
      ResultDesc: string;
      CheckoutRequestID?: string;
      CallbackMetadata?: {
        Item: Array<{ Name: string; Value: string | number }>;
      };
    };
  };
};

function getTimestamp(): string {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, "0");
  const day = String(now.getDate()).padStart(2, "0");
  const hours = String(now.getHours()).padStart(2, "0");
  const minutes = String(now.getMinutes()).padStart(2, "0");
  const seconds = String(now.getSeconds()).padStart(2, "0");
  return `${year}${month}${day}${hours}${minutes}${seconds}`;
}

async function fetchSafcomToken(): Promise<string> {
  const consumerKey = "uti6y4cO8n0L1yE1Pw0XwRYqAseG8hebkeLRMymnVWy4KWvv";
  const consumerSecret = "OADjXbVdsUouG1nsiTEelUt3NxtqKPfyHCgeNGrePbrsJe2IL1EC28aMtgrH8ago";

  const auth = Buffer.from(`${consumerKey}:${consumerSecret}`).toString("base64");

  const response = await fetch(
    "https://sandbox.safaricom.co.ke/oauth/v1/generate?grant_type=client_credentials",
    {
      method: "GET",
      headers: {
        Authorization: `Basic ${auth}`,
      },
    }
  );

  const data = (await response.json()) as SafaricomTokenResponse;

  if (!data.access_token) {
    throw new Error("Failed to get access token");
  }

  return data.access_token;
}

async function getCallbackUrl(): Promise<string> {
  try {
    const configDoc = await db.collection("config").doc("mpesa").get();
    const configData = configDoc.data();
    if (configData?.callbackUrl) {
      return configData.callbackUrl;
    }
  } catch (e) {
    logger.warn("Error fetching callback URL from config", e);
  }
  return "https://mpesacallback-hrumx4d5da-uc.a.run.app/mpesaCallback";
}

export const initiateStkPush = onRequest(async (req, res) => {
  try {
    const { phoneNumber, amount } = req.body;

    if (!phoneNumber || !amount) {
      res.status(400).json({
        success: false,
        error: "phoneNumber and amount are required",
      });
      return;
    }

    const parsedAmount = Number(amount);
    if (isNaN(parsedAmount) || parsedAmount <= 0) {
      res.status(400).json({
        success: false,
        error: "Invalid amount",
      });
      return;
    }

    const token = await fetchSafcomToken();

    const shortcode = "174379";
    const passkey = "bfb279f9aa9bdbcf158e97dd71a467cd2e0c893059b10f78e6b72ada1ed2c919";

    const timestamp = getTimestamp();
    const password = Buffer.from(`${shortcode}${passkey}${timestamp}`).toString("base64");

    const callbackUrl = await getCallbackUrl();

    const payload = {
      BusinessShortCode: shortcode,
      Password: password,
      Timestamp: timestamp,
      TransactionType: "CustomerPayBillOnline",
      Amount: Math.round(parsedAmount),
      PartyA: phoneNumber,
      PartyB: shortcode,
      PhoneNumber: phoneNumber,
      CallBackURL: callbackUrl,
      AccountReference: "MituyoApp",
      TransactionDesc: "Purchase",
    };

    const response = await fetch(
      "https://sandbox.safaricom.co.ke/mpesa/stkpush/v1/processrequest",
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(payload),
      }
    );

    const mpesaResponse = await response.json();

    res.status(200).json({
      success: true,
      ...mpesaResponse,
    });

  } catch (error: unknown) {
    const message = error instanceof Error ? error.message : "Unknown error";
    res.status(500).json({
      success: false,
      error: message,
    });
  }
});

export const mpesaCallback = onRequest(async (req, res) => {
  try {
    const callbackData = req.body as MpesaCallbackBody;
    const stkCallback = callbackData.Body?.stkCallback;

    if (!stkCallback) {
      logger.warn("Invalid M-Pesa callback payload", req.body);
      res.status(400).send("Invalid callback payload");
      return;
    }

    const resultCode = stkCallback.ResultCode;
    const resultDesc = stkCallback.ResultDesc;

    logger.info("M-Pesa callback received", { resultCode, resultDesc });

    res.status(200).json({
      ResultCode: "0",
      ResultDesc: "Success",
    });

    if (resultCode === 0) {
      const metadata = stkCallback.CallbackMetadata?.Item || [];

      const getValue = (name: string) =>
        metadata.find((item) => item.Name === name)?.Value;

      const receiptNumber = String(getValue("MpesaReceiptNumber") || "");
      const amount = Number(getValue("Amount") || 0);
      const phoneNumber = String(getValue("PhoneNumber") || "");
      const transactionDate = String(getValue("TransactionDate") || "");
      const checkoutRequestID = stkCallback.CheckoutRequestID || "";

      logger.info("Payment successful", {
        receiptNumber,
        amount,
        phoneNumber,
        transactionDate,
        checkoutRequestID,
      });

      const existing = await db
        .collection("mpesa_transactions")
        .doc(receiptNumber)
        .get();

      if (existing.exists) {
        logger.warn("Duplicate callback ignored", receiptNumber);
        return;
      }

      await db.collection("mpesa_transactions").doc(receiptNumber).set({
        receiptNumber,
        amount,
        phoneNumber,
        transactionDate,
        checkoutRequestID,
        status: "SUCCESS",
        raw: stkCallback,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      logger.info("Transaction saved successfully", receiptNumber);
    } else {
      logger.info("Payment failed or cancelled", {
        code: resultCode,
        description: resultDesc,
      });

      await db.collection("mpesa_transactions").add({
        status: "FAILED",
        resultCode,
        resultDesc,
        raw: stkCallback,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  } catch (error) {
    logger.error("Error processing M-Pesa callback", error);
  }
});