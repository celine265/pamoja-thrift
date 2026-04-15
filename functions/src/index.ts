

import {setGlobalOptions} from "firebase-functions";
import {onCall} from "firebase-functions/v2/https";
export const receivePayment = onCall((_request) => {
  return {message: "Ready to start payment process!"};
});
setGlobalOptions({maxInstances: 10});

