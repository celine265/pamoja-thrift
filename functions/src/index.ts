import { onCall, onRequest } from "firebase-functions/v2/https";
import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import * as logger from "firebase-functions/logger";
import * as admin from "firebase-admin";

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

type SafaricomTokenResponse = {
  access_token?: string;
};

async function fetchSafcomToken(): Promise<string> {
  const consumerKey = "uti6y4cO8n0L1yE1Pw0XwRYqAseG8hebkeLRMymnVWy4KWvv";
  const consumerSecret = "OADjXbVdsUouG1nsiTEelUt3NxtqKPfyHCgeNGrePbrsJe2IL1EC28aMtgrH8ago";

  const auth = Buffer.from(`${consumerKey}:${consumerSecret}`).toString("base64");

  try {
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

    return data.access_token as string;
  } catch (error) {
    console.error(error);
    throw new Error("Failed to fetch Safaricom token");
  }
}

function getTimestamp(): string {
  const date = new Date();
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");
  const hours = String(date.getHours()).padStart(2, "0");
  const minutes = String(date.getMinutes()).padStart(2, "0");
  const seconds = String(date.getSeconds()).padStart(2, "0");
  return `${year}${month}${day}${hours}${minutes}${seconds}`;
}

async function findPaymentStatusByReceipt(receiptNumber: string, phoneNumber: string, amount: number) {
  const fiveMinutesAgo = Date.now() - 5 * 60 * 1000;
  const snapshot = await db.collection("payment_status")
    .where("phoneNumber", "==", phoneNumber)
    .orderBy("createdAt", "desc")
    .limit(10)
    .get();

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const createdAt = data.createdAt?.toMillis() || 0;
    if (createdAt > fiveMinutesAgo && data.status === "PENDING" && Number(data.amount) === Number(amount)) {
      logger.info("Found payment_status by phone+amount fallback", { docId: doc.id, receiptNumber });
      return doc;
    }
  }
  logger.warn("No payment_status found by phone+amount fallback", { phoneNumber, amount });
  return null;
}

async function findPaymentStatusByCheckoutRequestId(checkoutRequestId: string) {
  const snapshot = await db.collection("payment_status")
    .where("checkoutRequestId", "==", checkoutRequestId)
    .limit(1)
    .get();

  if (!snapshot.empty) {
    logger.info("Found payment_status by checkoutRequestId", { checkoutRequestId });
    return snapshot.docs[0];
  }
  logger.warn("No payment_status found by checkoutRequestId", { checkoutRequestId });
  return null;
}

export const mpesaCallback = onRequest(async (req, res) => {
  logger.info("===== MPESA CALLBACK RECEIVED =====", {
    method: req.method,
    headers: req.headers,
    body: req.body,
  });

  try {
    const callbackData = req.body?.Body?.stkCallback;
    if (!callbackData) {
      logger.warn("Invalid M-Pesa callback payload - no stkCallback", req.body);
      res.status(200).send("OK");
      return;
    }

    const resultCode = callbackData.ResultCode;
    const resultDesc = callbackData.ResultDesc;
    const accountReference = callbackData.AccountReference;
    const checkoutRequestIdFromBody = callbackData.CheckoutRequestID;

    logger.info("M-Pesa callback parsed", {
      resultCode,
      resultDesc,
      accountReference,
      checkoutRequestIdFromBody,
    });

    res.status(200).json({
      ResultCode: "0",
      ResultDesc: "Success",
    });

    // IDEMPOTENCY CHECK: Check if already processed via checkoutRequestId
    if (checkoutRequestIdFromBody) {
      const existingByCheckout = await db
        .collection("payment_status")
        .where("checkoutRequestId", "==", checkoutRequestIdFromBody)
        .limit(1)
        .get();

      if (!existingByCheckout.empty) {
        const existingStatus = existingByCheckout.docs[0].data().status;
        if (existingStatus === "SUCCESS" || existingStatus === "FAILED") {
          logger.warn("Duplicate callback ignored - already processed via checkoutRequestId", checkoutRequestIdFromBody);
          return;
        }
      }
    }

    if (resultCode === 0) {
      logger.info("Processing SUCCESS payment");
      const metadata = callbackData.CallbackMetadata?.Item || [];
      const getValue = (name: string) => metadata.find((item: { Name: string; }) => item.Name === name)?.Value;

      const receiptNumber = getValue("MpesaReceiptNumber") as string;
      const amount = getValue("Amount");
      const phoneNumber = getValue("PhoneNumber");
      const transactionDate = getValue("TransactionDate");

      logger.info("Payment metadata extracted", {
        receiptNumber,
        amount,
        phoneNumber,
        transactionDate,
        accountReference,
      });

      // IDEMPOTENCY CHECK: Check if receipt already exists in mpesa_transactions
      if (receiptNumber) {
        try {
          const existing = await db
            .collection("mpesa_transactions")
            .doc(receiptNumber)
            .get();
          if (existing.exists) {
            logger.warn("Duplicate callback ignored - receipt already exists", receiptNumber);
            return;
          }
        } catch (e) {
          logger.error("Error checking duplicate", e);
        }
      }

      const transactionDoc: any = {
        receiptNumber,
        amount,
        phoneNumber,
        status: "SUCCESS",
        checkoutRequestID: checkoutRequestIdFromBody,
        raw: callbackData,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      };
      if (transactionDate) {
        transactionDoc.transactionDate = transactionDate;
      }

      await db.collection("mpesa_transactions").doc(receiptNumber as string).set(transactionDoc);
      logger.info("Transaction saved to mpesa_transactions", receiptNumber);

      let statusDocSnapshot = null;
      let lookupMethod = "";

      // Skip AccountReference lookup since it's now just branding
      logger.info("Skipping AccountReference lookup (used for branding only)");

      if (!statusDocSnapshot && checkoutRequestIdFromBody) {
        statusDocSnapshot = await findPaymentStatusByCheckoutRequestId(checkoutRequestIdFromBody);
        if (statusDocSnapshot) lookupMethod = "checkoutRequestId";
      }

      if (!statusDocSnapshot && phoneNumber && amount) {
        statusDocSnapshot = await findPaymentStatusByReceipt(receiptNumber as string, phoneNumber as string, Number(amount));
        if (statusDocSnapshot) lookupMethod = "phone+amount fallback";
      }

      if (!statusDocSnapshot) {
        logger.error("FAILED TO FIND payment_status document - ALL LOOKUP METHODS EXHAUSTED", {
          accountReference,
          checkoutRequestIdFromBody,
          phoneNumber,
          amount,
          receiptNumber,
        });
      } else {
        const statusDocId = statusDocSnapshot.id;
        const statusData = statusDocSnapshot.data();
        const now = Date.now();
        const nowDate = new Date();
        const year = nowDate.getFullYear().toString().substring(2);
        const month = String(nowDate.getMonth() + 1).padStart(2, "0");
        const day = String(nowDate.getDate()).padStart(2, "0");
        const hours = String(nowDate.getHours()).padStart(2, "0");
        const minutes = String(nowDate.getMinutes()).padStart(2, "0");
        const unique = now.toString(36).toUpperCase();
        const fullOrderId = `${year}${month}${day}${hours}${minutes}-${unique}`;

        logger.info("Updating payment_status to SUCCESS", {
          lookupMethod,
          statusDocId,
          orderId: fullOrderId,
          receiptNumber,
        });

        await db.collection("payment_status").doc(statusDocId).update({
          status: "SUCCESS",
          orderId: fullOrderId,
          receiptNumber: receiptNumber,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });

        logger.info("payment_status updated to SUCCESS");

        const items = statusData?.items || [];
        logger.info("Processing items for order creation", { itemCount: items.length });

        const sellerGroups: Record<string, any[]> = {};
        for (const item of items) {
          const sellerId = item.sellerId || "unknown";
          if (!sellerGroups[sellerId]) {
            sellerGroups[sellerId] = [];
          }
          sellerGroups[sellerId].push(item);
        }

        for (const [sellerId, sellerItems] of Object.entries(sellerGroups)) {
          const sellerTotal = sellerItems.reduce((sum: number, item: any) => sum + (item.price * item.quantity), 0);
          const orderId = `${fullOrderId}-${sellerId.substring(0, 8)}`;

          const existingOrder = await db.collection("orders").doc(orderId).get();
          if (existingOrder.exists) {
            logger.info("Order already exists, skipping", { orderId });
            continue;
          }

          logger.info("Creating order for seller", { sellerId, orderId, total: sellerTotal });

          await db.collection("orders").doc(orderId).set({
            customerId: statusData?.customerId || "",
            customerEmail: statusData?.customerEmail || "",
            customerPhone: statusData?.customerPhone || "",
            deliveryAddress: statusData?.deliveryAddress || "",
            items: sellerItems,
            totalAmount: sellerTotal,
            sellerId: sellerId,
            status: "pending",
            paymentMethod: "mpesa",
            paymentStatus: "paid",
            mpesaReceiptNumber: receiptNumber,
            mpesaCheckoutRequestId: statusData?.checkoutRequestId || "",
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          logger.info("Order created successfully", { orderId });
        }

        logger.info("All orders created for payment", { fullOrderId });
      }
    } else {
      logger.info("Payment failed or cancelled", {
        code: resultCode,
        description: resultDesc,
        accountReference,
      });

      await db.collection("mpesa_transactions").add({
        status: "FAILED",
        resultCode,
        resultDesc,
        raw: callbackData,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      let failedDocSnapshot = null;
      if (accountReference && accountReference !== "Velmique") {
        failedDocSnapshot = await db.collection("payment_status").doc(accountReference).get();
      }
      if (!failedDocSnapshot && callbackData.CheckoutRequestID) {
        failedDocSnapshot = await findPaymentStatusByCheckoutRequestId(callbackData.CheckoutRequestID);
      }
      if (failedDocSnapshot?.exists) {
        await db.collection("payment_status").doc(failedDocSnapshot.id).update({
          status: "FAILED",
          errorMessage: resultDesc,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        logger.info("payment_status updated to FAILED", { docId: failedDocSnapshot.id });
      }
    }
  } catch (error) {
    logger.error("Error processing M-Pesa callback", error);
  }
});

export const makepayment = onCall(async (request) => {
  try {
    const data = request.data;
    if (!data) {
      throw new Error("Request data is missing");
    }

    const { paymentMethod, amount, checkoutId, customerId, customerEmail, customerPhone, deliveryAddress, items } = data;

    if (!paymentMethod) {
      throw new Error("paymentMethod is required");
    }

    if (paymentMethod === "cod" || paymentMethod === "cash_on_delivery") {
      return {
        success: true,
        paymentMethod: "cash_on_delivery",
        message: "Cash on Delivery selected. Order will be created in app.",
      };
    }

    if (paymentMethod === "mpesa") {
      const { phoneNumber } = data;
      if (!phoneNumber || !amount) {
        throw new Error("phoneNumber and amount are required for M-Pesa");
      }

      const phone = phoneNumber.replace(/^0/, "254");
      const parsedAmount = Number(amount);

      if (isNaN(parsedAmount) || parsedAmount <= 0) {
        throw new Error("Amount must be a valid number greater than 0");
      }

      const token = await fetchSafcomToken();
      const shortcode = "174379";
      const passkey = "bfb279f9aa9bdbcf158e97dd71a467cd2e0c893059b10f78e6b72ada1ed2c919";
      const timestamp = getTimestamp();
      const password = Buffer.from(`${shortcode}${passkey}${timestamp}`).toString("base64");
      const callbackUrl = "https://us-central1-pamoja-thrift.cloudfunctions.net/mpesaCallback";

      const payload = {
        BusinessShortCode: shortcode,
        Password: password,
        Timestamp: timestamp,
        TransactionType: "CustomerPayBillOnline",
        Amount: Math.round(parsedAmount),
        PartyA: phone,
        PartyB: shortcode,
        PhoneNumber: phone,
        CallBackURL: callbackUrl,

        // 👇 CHANGE HERE
        AccountReference: "MITUYO",   // 👈 what user sees in SMS
        TransactionDesc: `Order ${checkoutId}`, // 👈 optional but useful

      };

      const response = await fetch("https://sandbox.safaricom.co.ke/mpesa/stkpush/v1/processrequest", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(payload),
      });

      const mpesaResponse = await response.json();

      if (!response.ok) {
        console.error("M-PESA API error:", mpesaResponse);
        throw new Error(mpesaResponse?.errorMessage || "M-PESA request failed");
      }

      const checkoutRequestId = mpesaResponse.CheckoutRequestID;
      const docId = checkoutId || `CHK-${Date.now()}`;

      await db.collection("payment_status").doc(docId).set({
        status: "PENDING",
        checkoutRequestId: checkoutRequestId,
        amount: parsedAmount,
        phoneNumber: phone,
        paymentMethod: "mpesa",
        customerId: customerId || "",
        customerEmail: customerEmail || "",
        customerPhone: customerPhone || "",
        deliveryAddress: deliveryAddress || "",
        items: items || [],
        totalAmount: parsedAmount,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return {
        success: true,
        paymentMethod: "mpesa",
        CheckoutRequestID: checkoutRequestId,
        checkoutId: docId,
        data: mpesaResponse,
      };
    }

    throw new Error("Invalid payment method. Use 'mpesa' or 'cod'");
  } catch (error: any) {
    console.error("makePayment error:", error);
    throw new Error(error.message || "Failed to process payment");
  }
});

export const orders_onCreate = onDocumentCreated(
  "orders/{orderId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
      logger.warn("No data found in order document");
      return;
    }

    const orderData = snapshot.data();
    const sellerId = orderData?.sellerId;
    const totalAmount = orderData?.totalAmount;

    if (!sellerId) {
      logger.warn("Order missing sellerId, skipping notification");
      return;
    }

    logger.info("Processing new order notification", { sellerId, totalAmount });

    const topic = `seller_${sellerId}`;
    const title = "New Order Received 🛒";
    const body = totalAmount
      ? `You have a new order worth KES ${totalAmount}`
      : "You have a new order";

    const message = {
      notification: {
        title: title,
        body: body,
      },
      data: {
        type: "ORDER",
        orderId: event.params.orderId,
        title: title,
        body: body,
      },
      topic: topic,
      android: {
        priority: "high" as const,
        notification: {
          channel_id: "orders_channel",
          priority: "high" as const,
        },
      },
    };

    try {
      const response = await messaging.send(message);
      logger.info("Notification sent successfully", {
        messageId: response,
        topic: topic,
        sellerId: sellerId,
      });
    } catch (error) {
      logger.error("Error sending notification", { error, sellerId });
      throw error;
    }
  },
);

export const messages_onCreate = onDocumentCreated(
  "messages/{messageId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
      logger.warn("No data found in message document");
      return;
    }

    const messageData = snapshot.data();
    const senderId = messageData?.senderId;
    const senderName = messageData?.senderName;
    const conversationId = messageData?.conversationId;
    const text = messageData?.text || "";
    const participantIds = messageData?.participantIds as string[] | undefined;

    if (!senderId || !conversationId || !participantIds || participantIds.length < 2) {
      logger.warn("Message missing senderId, conversationId, or participantIds, skipping notification");
      return;
    }

    const recipientId = participantIds.find((id: string) => id !== senderId);
    if (!recipientId) {
      logger.warn("Could not determine recipient, skipping notification");
      return;
    }

    logger.info("Processing new message notification", { senderId, recipientId, conversationId });

    // Determine recipient's role
    let topic: string;
    try {
      const recipientDoc = await db.collection("users").doc(recipientId).get();
      const recipientRole = recipientDoc.data()?.role || "buyer";
      topic = `${recipientRole}_${recipientId}`;
    } catch (error) {
      logger.error("Error fetching recipient role", { error, recipientId });
      topic = `buyer_${recipientId}`;
    }

    const body = text.length > 100 ? text.substring(0, 100) + "..." : text;

    const message = {
      notification: {
        title: `New message from ${senderName}`,
        body: body,
      },
      data: {
        type: "MESSAGE",
        conversationId: conversationId,
        senderName: senderName || "",
        body: body,
        title: `New message from ${senderName}`,
      },
      topic: topic,
      android: {
        priority: "high" as const,
        notification: {
          channel_id: "messages_channel",
          priority: "high" as const,
        },
      },
    };

    try {
      const response = await messaging.send(message);
      logger.info("Message notification sent successfully", {
        messageId: response,
        topic: topic,
        recipientId: recipientId,
      });
    } catch (error) {
      logger.error("Error sending message notification", { error, recipientId });
    }
  },
);

export const orders_onUpdate = onDocumentUpdated(
  "orders/{orderId}",
  async (event) => {
    const beforeData = event.data?.before.data();
    const afterData = event.data?.after.data();

    if (!beforeData || !afterData) {
      logger.warn("No data found in order update event");
      return;
    }

    const oldStatus = beforeData.status;
    const newStatus = afterData.status;

    if (oldStatus === newStatus) {
      return;
    }

    const customerId = afterData.customerId;
    const orderId = event.params.orderId;

    if (!customerId) {
      logger.warn("Order missing customerId, skipping notification");
      return;
    }

    logger.info("Processing order status update notification", { orderId, oldStatus, newStatus, customerId });

    const topic = `buyer_${customerId}`;
    const title = "Order Status Updated";
    const body = `Your order status has been updated from ${oldStatus} to ${newStatus}`;

    const message = {
      notification: {
        title: title,
        body: body,
      },
      data: {
        type: "ORDER",
        orderId: orderId,
        newStatus: newStatus,
        title: title,
        body: body,
      },
      topic: topic,
      android: {
        priority: "high" as const,
        notification: {
          channel_id: "orders_channel",
          priority: "high" as const,
        },
      },
    };

    try {
      const response = await messaging.send(message);
      logger.info("Order status notification sent successfully", {
        messageId: response,
        topic: topic,
        buyerId: buyerId,
      });
    } catch (error) {
      logger.error("Error sending order status notification", { error, buyerId });
    }
  },
);