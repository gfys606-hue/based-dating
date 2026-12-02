import { createHmac, randomBytes } from "node:crypto";

export type OAuth1Credentials = {
  apiKey: string;
  apiKeySecret: string;
  accessToken: string;
  accessTokenSecret: string;
};

// RFC 3986 percent-encoding (stricter than encodeURIComponent: also escapes !*'())
export function percentEncode(value: string): string {
  return encodeURIComponent(value).replace(
    /[!*'()]/g,
    c => "%" + c.charCodeAt(0).toString(16).toUpperCase()
  );
}

function buildBaseString(method: string, url: string, params: Record<string, string>): string {
  const sortedParamString = Object.keys(params)
    .sort()
    .map(key => `${percentEncode(key)}=${percentEncode(params[key])}`)
    .join("&");

  return [method.toUpperCase(), percentEncode(url), percentEncode(sortedParamString)].join("&");
}

/**
 * Builds an OAuth 1.0a "Authorization" header for an X API v2 request.
 * Only query-string params are part of the signature (a JSON request body is
 * never included) — see https://developer.x.com/en/docs/authentication/oauth-1-0a.
 * Pass the same queryParams here as you actually send on the URL.
 */
export function buildOAuth1Header(
  method: string,
  url: string,
  queryParams: Record<string, string>,
  creds: OAuth1Credentials
): string {
  const oauthParams: Record<string, string> = {
    oauth_consumer_key: creds.apiKey,
    oauth_nonce: randomBytes(16).toString("hex"),
    oauth_signature_method: "HMAC-SHA1",
    oauth_timestamp: Math.floor(Date.now() / 1000).toString(),
    oauth_token: creds.accessToken,
    oauth_version: "1.0"
  };

  const baseString = buildBaseString(method, url, { ...queryParams, ...oauthParams });
  const signingKey = `${percentEncode(creds.apiKeySecret)}&${percentEncode(creds.accessTokenSecret)}`;
  const signature = createHmac("sha1", signingKey).update(baseString).digest("base64");

  const headerParams = { ...oauthParams, oauth_signature: signature };

  const header = Object.keys(headerParams)
    .sort()
    .map(key => `${percentEncode(key)}="${percentEncode(headerParams[key])}"`)
    .join(", ");

  return `OAuth ${header}`;
}
