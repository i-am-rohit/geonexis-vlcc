import type {
  ApiListResponse,
  CreateUserPayload,
  Executive,
  LoginResponse,
  UpdateUserPayload,
  UserProfile,
  UserTrack,
  UserActivitySummary,
} from "../types";

// Dev: Vite proxies /api → backend (see vite.config.ts + config/api.env).
// Prod: set VITE_API_BASE_URL to your deployed API origin.
const API_BASE = import.meta.env.VITE_API_BASE_URL ?? "";
const API_V1 = `${API_BASE}/api/v1`;

export class ApiError extends Error {
  constructor(
    message: string,
    public status: number,
  ) {
    super(message);
    this.name = "ApiError";
  }
}

const CREDENTIAL_ERROR_PATTERN =
  /invalid credentials|incorrect credentials|invalid email or password|user not found/i;

export function formatLoginError(err: unknown): string {
  if (err instanceof ApiError) {
    if (err.status === 401 || CREDENTIAL_ERROR_PATTERN.test(err.message)) {
      return "Incorrect credentials";
    }
    return err.message;
  }
  if (err instanceof Error) {
    if (CREDENTIAL_ERROR_PATTERN.test(err.message)) {
      return "Incorrect credentials";
    }
    return err.message;
  }
  return "Incorrect credentials";
}

async function parseError(response: Response): Promise<string> {
  try {
    const body = await response.json();
    if (body?.error?.message) return body.error.message;
    if (body?.detail) return typeof body.detail === "string" ? body.detail : JSON.stringify(body.detail);
    return response.statusText;
  } catch {
    return response.statusText;
  }
}

async function request<T>(path: string, init: RequestInit = {}, token?: string | null): Promise<T> {
  const headers = new Headers(init.headers);
  if (!headers.has("Content-Type") && init.body) {
    headers.set("Content-Type", "application/json");
  }
  if (token) {
    headers.set("Authorization", `Bearer ${token}`);
  }

  const response = await fetch(`${API_V1}${path}`, { ...init, headers });
  if (!response.ok) {
    throw new ApiError(await parseError(response), response.status);
  }
  if (response.status === 204) {
    return undefined as T;
  }
  return response.json() as Promise<T>;
}

export const api = {
  login: (email: string, password: string) =>
    request<LoginResponse>("/auth/login", {
      method: "POST",
      body: JSON.stringify({ email, password }),
    }),

  me: (token: string) => request<UserProfile>("/auth/me", {}, token),

  listExecutives: (token: string) =>
    request<ApiListResponse<Executive[]>>("/manager/executives", {}, token),

  getUserTrack: (token: string, userId: string, onDate?: string) => {
    const query = onDate ? `?on_date=${encodeURIComponent(onDate)}` : "";
    return request<ApiListResponse<UserTrack>>(`/manager/users/${userId}/track${query}`, {}, token);
  },

  getUserActivitySummary: (
    token: string,
    userId: string,
    params?: { days?: number; fromDate?: string; toDate?: string },
  ) => {
    const query = new URLSearchParams();
    if (params?.days) query.set("days", String(params.days));
    if (params?.fromDate) query.set("from_date", params.fromDate);
    if (params?.toDate) query.set("to_date", params.toDate);
    const suffix = query.toString() ? `?${query.toString()}` : "";
    return request<ApiListResponse<UserActivitySummary>>(
      `/manager/users/${userId}/activity-summary${suffix}`,
      {},
      token,
    );
  },

  closeCheckIn: (token: string, userId: string) =>
    request<ApiListResponse<Executive>>(
      `/manager/users/${userId}/close-checkin`,
      { method: "POST" },
      token,
    ),

  createUser: (token: string, payload: CreateUserPayload) =>
    request<ApiListResponse<Executive>>(
      "/manager/users",
      { method: "POST", body: JSON.stringify(payload) },
      token,
    ),

  updateUser: (token: string, userId: string, payload: UpdateUserPayload) =>
    request<ApiListResponse<Executive>>(
      `/manager/users/${userId}`,
      { method: "PATCH", body: JSON.stringify(payload) },
      token,
    ),

  deleteUser: (token: string, userId: string) =>
    request<{ message: string }>(`/manager/users/${userId}`, { method: "DELETE" }, token),

  logout: (token: string, refreshToken?: string | null) =>
    request<{ message: string }>(
      "/auth/logout",
      { method: "POST", body: JSON.stringify({ refresh_token: refreshToken }) },
      token,
    ),
};
