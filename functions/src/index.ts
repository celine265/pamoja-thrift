import { onCall } from "firebase-functions/v2/https";

type SafaricomTokenResponse = {
  access_token?: string;
};

async function fetchSafcomToken(): Promise<string> {
  const consumerKey =
    "uti6y4cO8n0L1yE1Pw0XwRYqAseG8hebkeLRMymnVWy4KWvv";
  const consumerSecret =
    "OADjXbVdsUouG1nsiTEelUt3NxtqKPfyHCgeNGrePbrsJe2IL1EC28aMtgrH8ago";

  const auth = Buffer.from(
    `${consumerKey}:${consumerSecret}`
  ).toString("base64");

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

export const receivePayment = onCall(async () => {
  try {
    const token = await fetchSafcomToken();
    return { message: "Token fetched successfully", access_token: token };
  } catch (error) {
    console.error("Error in receivePayment function:", error);
    throw new Error("Failed to receive payment");
  }

});

