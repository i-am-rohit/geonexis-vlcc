import type { FormEvent, ReactNode } from "react";
import { useState } from "react";
import { useAuth } from "../auth/AuthContext";
import { formatLoginError } from "../api/client";
import { BrandLogo } from "../components/BrandLogo";
import { defaultAdminCredentials } from "../config/devCredentials";

function InputField({
  label,
  type = "text",
  value,
  onChange,
  placeholder,
  autoComplete,
  icon,
  endAdornment,
}: {
  label: string;
  type?: string;
  value: string;
  onChange: (value: string) => void;
  placeholder: string;
  autoComplete?: string;
  icon: ReactNode;
  endAdornment?: ReactNode;
}) {
  return (
    <label className="login-field">
      <span>{label}</span>
      <div className="login-input-wrap">
        <span className="login-input-icon" aria-hidden="true">
          {icon}
        </span>
        <input
          type={type}
          value={value}
          onChange={(e) => onChange(e.target.value)}
          placeholder={placeholder}
          autoComplete={autoComplete}
          required
        />
        {endAdornment}
      </div>
    </label>
  );
}

export function LoginPage() {
  const { login } = useAuth();
  const [email, setEmail] = useState(
    import.meta.env.DEV ? defaultAdminCredentials.email : "",
  );
  const [password, setPassword] = useState(
    import.meta.env.DEV ? defaultAdminCredentials.password : "",
  );
  const [showPassword, setShowPassword] = useState(false);
  const [rememberMe, setRememberMe] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  async function handleSubmit(event: FormEvent) {
    event.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await login(email, password);
    } catch (err) {
      setError(formatLoginError(err));
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="login-page">
      <div className="login-bg" aria-hidden="true" />
      <div className="login-overlay" aria-hidden="true" />

      <div className="login-layout animate-in">
        <section className="login-brand">
          <BrandLogo />
        </section>

        <section className="login-panel">
          <form onSubmit={handleSubmit} className="login-form stack">
            <InputField
              label="Email"
              type="email"
              value={email}
              onChange={setEmail}
              placeholder="Email or phone"
              autoComplete="username"
              icon={
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8">
                  <path d="M4 6h16v12H4z" />
                  <path d="m4 7 8 6 8-6" />
                </svg>
              }
            />

            <InputField
              label="Password"
              type={showPassword ? "text" : "password"}
              value={password}
              onChange={setPassword}
              placeholder="Password"
              autoComplete="current-password"
              icon={
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8">
                  <rect x="5" y="11" width="14" height="10" rx="2" />
                  <path d="M8 11V8a4 4 0 1 1 8 0v3" />
                </svg>
              }
              endAdornment={
                <button
                  type="button"
                  className="login-eye-btn"
                  onClick={() => setShowPassword((current) => !current)}
                  aria-label={showPassword ? "Hide password" : "Show password"}
                >
                  {showPassword ? (
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8">
                      <path d="M3 12s3.5-6 9-6 9 6 9 6-3.5 6-9 6-9-6-9-6Z" />
                      <circle cx="12" cy="12" r="3" />
                    </svg>
                  ) : (
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8">
                      <path d="M3 3l18 18" />
                      <path d="M10.7 10.7A3 3 0 0 0 12 15a3 3 0 0 0 2.3-4.3" />
                      <path d="M6.6 6.6C4.7 8 3.5 10 3 12s3.5 6 9 6c1.8 0 3.4-.5 4.7-1.3" />
                      <path d="M9.9 5.1A10.8 10.8 0 0 1 12 5c5.5 0 9 6 9 6a15.6 15.6 0 0 1-3.2 3.8" />
                    </svg>
                  )}
                </button>
              }
            />

            <div className="login-row">
              <label className="login-remember">
                <input
                  type="checkbox"
                  checked={rememberMe}
                  onChange={(e) => setRememberMe(e.target.checked)}
                />
                <span>Remember me</span>
              </label>
              <button type="button" className="login-link-btn">
                Forgot Password?
              </button>
            </div>

            {error && (
              <div className="alert alert-error" role="alert">
                {error}
              </div>
            )}

            <button type="submit" className="btn-login" disabled={submitting}>
              {submitting ? "Signing in..." : "Sign In"}
            </button>

            <div className="login-divider">
              <span />
              <p>OR</p>
              <span />
            </div>

            <button type="button" className="btn-google" disabled>
              <img src="/assets/google-logo.png" alt="" />
              Sign in with Google
            </button>
          </form>
        </section>
      </div>
    </div>
  );
}
