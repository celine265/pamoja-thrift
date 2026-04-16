import {onCall} from "firebase-functions/v2/https";
import fetch from "node-fetch";

type SafaricomTokenResponse = {
  access_token?: string;
};

export const makepayment = onCall(async () => {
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

    return {
      message: "Access token generated successfully",
      access_token: data.access_token,
    };
  } catch (error) {
    console.error(error);
    throw new Error("Failed to get access token");
  }
});
