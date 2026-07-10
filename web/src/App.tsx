import { AuthProvider, useAuth } from "./auth/AuthContext";
import { BrandLogo } from "./components/BrandLogo";
import { LoadingSpinner } from "./components/LoadingSpinner";
import { DashboardPage } from "./pages/DashboardPage";
import { LoginPage } from "./pages/LoginPage";

function AppShell() {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="loading-screen gradient-bg">
        <BrandLogo />
        <LoadingSpinner />
      </div>
    );
  }

  return user ? <DashboardPage /> : <LoginPage />;
}

export default function App() {
  return (
    <AuthProvider>
      <AppShell />
    </AuthProvider>
  );
}
