import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from "react";
import { api, registerAccessTokenRefresh } from "../api/client";
import type { UserProfile } from "../types";

interface AuthState {
  user: UserProfile | null;
  accessToken: string | null;
  refreshToken: string | null;
  loading: boolean;
  login: (email: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
  refreshProfile: () => Promise<void>;
}

const AuthContext = createContext<AuthState | null>(null);

const ACCESS_KEY = "geonexis.web.access";
const REFRESH_KEY = "geonexis.web.refresh";

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<UserProfile | null>(null);
  const [accessToken, setAccessToken] = useState<string | null>(null);
  const [refreshToken, setRefreshToken] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  const clearSession = useCallback(() => {
    setUser(null);
    setAccessToken(null);
    setRefreshToken(null);
    localStorage.removeItem(ACCESS_KEY);
    localStorage.removeItem(REFRESH_KEY);
  }, []);

  useEffect(() => {
    const storedAccess = localStorage.getItem(ACCESS_KEY);
    const storedRefresh = localStorage.getItem(REFRESH_KEY);
    if (!storedAccess) {
      setLoading(false);
      return;
    }

    const restore = async () => {
      try {
        let token = storedAccess;
        let profile = await api.me(token).catch(async (err) => {
          if (storedRefresh && err instanceof Error) {
            const pair = await api.refresh(storedRefresh);
            token = pair.access_token;
            localStorage.setItem(ACCESS_KEY, pair.access_token);
            localStorage.setItem(REFRESH_KEY, pair.refresh_token);
            setAccessToken(pair.access_token);
            setRefreshToken(pair.refresh_token);
            return api.me(token);
          }
          throw err;
        });
        if (profile.role !== "manager" && profile.role !== "super_admin") {
          clearSession();
          return;
        }
        setUser(profile);
        setAccessToken(token);
        setRefreshToken(localStorage.getItem(REFRESH_KEY));
      } catch {
        clearSession();
      } finally {
        setLoading(false);
      }
    };

    void restore();
  }, [clearSession]);

  useEffect(() => {
    registerAccessTokenRefresh(async () => {
      const storedRefresh = localStorage.getItem(REFRESH_KEY) ?? refreshToken;
      if (!storedRefresh) {
        clearSession();
        return null;
      }
      try {
        const pair = await api.refresh(storedRefresh);
        localStorage.setItem(ACCESS_KEY, pair.access_token);
        localStorage.setItem(REFRESH_KEY, pair.refresh_token);
        setAccessToken(pair.access_token);
        setRefreshToken(pair.refresh_token);
        return pair.access_token;
      } catch {
        clearSession();
        return null;
      }
    });
    return () => registerAccessTokenRefresh(null);
  }, [refreshToken, clearSession]);

  const login = useCallback(async (email: string, password: string) => {
    const response = await api.login(email, password);
    if (response.user.role !== "manager" && response.user.role !== "super_admin") {
      throw new Error("Only manager or super admin accounts can access this portal.");
    }
    setUser(response.user);
    setAccessToken(response.access_token);
    setRefreshToken(response.refresh_token);
    localStorage.setItem(ACCESS_KEY, response.access_token);
    localStorage.setItem(REFRESH_KEY, response.refresh_token);
  }, []);

  const logout = useCallback(async () => {
    if (accessToken) {
      try {
        await api.logout(accessToken, refreshToken);
      } catch {
        // Clear local session even if server logout fails.
      }
    }
    clearSession();
  }, [accessToken, refreshToken, clearSession]);

  const refreshProfile = useCallback(async () => {
    if (!accessToken) return;
    const profile = await api.me(accessToken);
    if (profile.role !== "manager" && profile.role !== "super_admin") {
      clearSession();
      return;
    }
    setUser(profile);
  }, [accessToken, clearSession]);

  const value = useMemo(
    () => ({ user, accessToken, refreshToken, loading, login, logout, refreshProfile }),
    [user, accessToken, refreshToken, loading, login, logout, refreshProfile],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error("useAuth must be used within AuthProvider");
  }
  return context;
}
