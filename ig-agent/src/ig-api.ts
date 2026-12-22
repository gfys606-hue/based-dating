import { config } from "./config.js";

const BASE = `https://graph.facebook.com/${config.graphApiVersion}`;

function withToken(params: Record<string, string>): string {
  return new URLSearchParams({ ...params, access_token: config.ig.accessToken }).toString();
}

async function graphGet<T>(path: string, params: Record<string, string> = {}): Promise<T> {
  const response = await fetch(`${BASE}${path}?${withToken(params)}`);
  const body = await response.json();
  if (!response.ok) throw new Error(`Graph API GET ${path} failed (${response.status}): ${JSON.stringify(body)}`);
  return body as T;
}

async function graphPost<T>(path: string, params: Record<string, string>): Promise<T> {
  const response = await fetch(`${BASE}${path}?${withToken(params)}`, { method: "POST" });
  const body = await response.json();
  if (!response.ok) throw new Error(`Graph API POST ${path} failed (${response.status}): ${JSON.stringify(body)}`);
  return body as T;
}

export type IgMedia = { id: string; timestamp: string };

export type IgComment = {
  id: string;
  text: string;
  timestamp: string;
  username?: string;
  from?: { id: string; username?: string };
};

export type IgConversationMessage = {
  id: string;
  from?: { id: string; username?: string };
  to?: { data: { id: string; username?: string }[] };
  message?: string;
  created_time: string;
};

export type IgConversation = {
  id: string;
  participants?: { data: { id: string; username?: string }[] };
  messages?: { data: IgConversationMessage[] };
};

/** The account's own recent posts (reels/images/carousels), newest first. */
export async function recentOwnMedia(limit: number): Promise<IgMedia[]> {
  const body = await graphGet<{ data: IgMedia[] }>(`/${config.ig.businessId}/media`, {
    fields: "id,timestamp",
    limit: String(limit)
  });
  return body.data ?? [];
}

/** Top-level comments on one of the account's own posts. */
export async function commentsOn(mediaId: string): Promise<IgComment[]> {
  const body = await graphGet<{ data: IgComment[] }>(`/${mediaId}/comments`, {
    fields: "id,text,timestamp,username,from"
  });
  return body.data ?? [];
}

/** Public reply to a comment on one of the account's own posts. */
export async function replyToComment(commentId: string, message: string): Promise<string> {
  const body = await graphPost<{ id: string }>(`/${commentId}/replies`, { message });
  return body.id;
}

/**
 * Open Instagram DM conversations with the account, newest activity first, each with its most
 * recent messages inlined. Used to find people who messaged Based first — the only people
 * Instagram's messaging policy allows the account to message back, since Meta's platform rules
 * (and the standard 24-hour messaging window) forbid a business account from opening a DM with
 * someone who hasn't contacted it first.
 */
export async function recentConversations(limit: number): Promise<IgConversation[]> {
  const body = await graphGet<{ data: IgConversation[] }>(`/${config.ig.businessId}/conversations`, {
    platform: "instagram",
    fields: `participants,messages.limit(5){message,from,to,created_time}`,
    limit: String(limit)
  });
  return body.data ?? [];
}

/** Reply inside an already-open conversation (the other person messaged first). */
export async function sendMessage(recipientIgsid: string, text: string): Promise<void> {
  await graphPost(`/${config.ig.businessId}/messages`, {
    recipient: JSON.stringify({ id: recipientIgsid }),
    message: JSON.stringify({ text })
  });
}

/** Best-effort profile lookup for someone the account can message (in an open conversation). */
export async function lookupProfile(igsid: string): Promise<{ username?: string; name?: string }> {
  try {
    return await graphGet<{ username?: string; name?: string }>(`/${igsid}`, {
      fields: "username,name"
    });
  } catch {
    // Not always permitted outside an active conversation window — degrade gracefully.
    return {};
  }
}
