import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { LoadingSpinner } from "../components/LoadingSpinner";
import { ManagerLayout, type ManagerPage } from "../components/ManagerLayout";
import { ExecutiveTable } from "../components/ManagerComponents";
import { ExecutiveTrackPage } from "../pages/ExecutiveTrackPage";
import { ManageAccountsPage } from "../pages/ManageAccountsPage";
import { ManagerTeamPage } from "../pages/ManagerTeamPage";
import type { Executive } from "../types";

interface ExecutiveTrackNav {
  executive: Executive;
  selectedDate?: string;
  parentManagerId?: string;
}

interface DashboardContentProps {
  onRegisterRefresh: (refresh: () => void) => void;
  canSelectManager: boolean;
  onSelectExecutive: (executive: Executive) => void;
  onSelectManager: (manager: Executive) => void;
}

function DashboardContent({
  onRegisterRefresh,
  canSelectManager,
  onSelectExecutive,
  onSelectManager,
}: DashboardContentProps) {
  const { accessToken } = useAuth();
  const [executives, setExecutives] = useState<Executive[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState("");

  const loadExecutives = useCallback(async () => {
    if (!accessToken) return;
    setLoading(true);
    setError(null);
    try {
      const response = await api.listExecutives(accessToken);
      setExecutives(response.data ?? []);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load executives");
    } finally {
      setLoading(false);
    }
  }, [accessToken]);

  useEffect(() => {
    void loadExecutives();
  }, [loadExecutives]);

  useEffect(() => {
    onRegisterRefresh(loadExecutives);
  }, [loadExecutives, onRegisterRefresh]);

  const filteredExecutives = useMemo(() => {
    const query = search.trim().toLowerCase();
    if (!query) return executives;
    return executives.filter((executive) =>
      [
        executive.full_name,
        executive.email,
        executive.employee_id,
        executive.department,
        executive.designation,
        executive.state,
        executive.work_location,
        executive.manager_name,
      ]
        .filter(Boolean)
        .some((value) => value!.toLowerCase().includes(query)),
    );
  }, [executives, search]);

  const fieldTeam = useMemo(
    () => executives.filter((user) => user.role === "executive"),
    [executives],
  );

  const stats = useMemo(() => {
    const active = fieldTeam.filter((executive) => executive.is_active).length;
    return {
      total: fieldTeam.length,
      active,
      inactive: fieldTeam.length - active,
    };
  }, [fieldTeam]);

  return (
    <>
      <section className="stats-grid">
        <article className="stat-card glass-card">
          <span className="stat-label">Total Executives</span>
          <strong className="stat-value">{stats.total}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Active</span>
          <strong className="stat-value stat-value--success">{stats.active}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Inactive</span>
          <strong className="stat-value stat-value--muted">{stats.inactive}</strong>
        </article>
      </section>

      <section className="panel glass-card animate-in">
        <div className="panel-header">
          <div>
            <h2>User Directory</h2>
            <p className="panel-subtitle">
              {canSelectManager
                ? "Click an executive for track details, or a manager to view their team's executive activity"
                : "Click an executive row to open their activity and track details"}
            </p>
          </div>
          <div className="panel-tools">
            <input
              className="search-input"
              type="search"
              placeholder="Search by name, email, place, department..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
            <button type="button" className="ghost" onClick={() => void loadExecutives()}>
              Refresh
            </button>
          </div>
        </div>

        {loading && <LoadingSpinner label="Loading executives..." />}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}
        {!loading && !error && (
          <ExecutiveTable
            executives={filteredExecutives}
            totalCount={executives.length}
            onSelectExecutive={onSelectExecutive}
            onSelectManager={canSelectManager ? onSelectManager : undefined}
            hideCreateAction
          />
        )}
      </section>
    </>
  );
}

interface ManageAccountsContentProps {
  onRegisterRefresh: (refresh: () => void) => void;
}

function ManageAccountsContent({ onRegisterRefresh }: ManageAccountsContentProps) {
  const refreshRef = useRef<() => void>(() => {});

  useEffect(() => {
    onRegisterRefresh(() => refreshRef.current());
  }, [onRegisterRefresh]);

  return <ManageAccountsPage onRegisterRefresh={(fn) => { refreshRef.current = fn; }} />;
}

export function DashboardPage() {
  const { user, accessToken } = useAuth();
  const [page, setPage] = useState<ManagerPage>("dashboard");
  const [allUsers, setAllUsers] = useState<Executive[]>([]);
  const [managerNav, setManagerNav] = useState<Executive | null>(null);
  const [trackNav, setTrackNav] = useState<ExecutiveTrackNav | null>(null);
  const refreshRef = useRef<() => void>(() => {});

  const canSelectManager = user?.role === "super_admin";

  const loadDirectoryUsers = useCallback(async () => {
    if (!accessToken) return;
    try {
      const response = await api.listExecutives(accessToken);
      setAllUsers(response.data ?? []);
    } catch {
      // Directory list is optional for manager team navigation.
    }
  }, [accessToken]);

  useEffect(() => {
    if (canSelectManager) {
      void loadDirectoryUsers();
    }
  }, [canSelectManager, loadDirectoryUsers]);

  const handleRegisterRefresh = useCallback((refresh: () => void) => {
    refreshRef.current = async () => {
      await refresh();
      if (canSelectManager) {
        await loadDirectoryUsers();
      }
    };
  }, [canSelectManager, loadDirectoryUsers]);

  const openExecutiveTrack = useCallback((executive: Executive, parentManagerId?: string) => {
    setTrackNav({ executive, parentManagerId });
    setPage("dashboard");
  }, []);

  const openManagerTeam = useCallback((manager: Executive) => {
    setManagerNav(manager);
    setTrackNav(null);
    setPage("dashboard");
  }, []);

  const handleDeleteExecutive = useCallback(
    async (executive: Executive) => {
      if (!accessToken) return;
      await api.deleteUser(accessToken, executive.id);
      setTrackNav(null);
      setManagerNav(null);
      await refreshRef.current();
    },
    [accessToken],
  );

  const handleExecutiveUpdated = useCallback((executive: Executive) => {
    setTrackNav((current) =>
      current && current.executive.id === executive.id
        ? { ...current, executive }
        : current,
    );
    setAllUsers((current) => current.map((item) => (item.id === executive.id ? executive : item)));
  }, []);

  const handleSelectDate = useCallback((date: string) => {
    setTrackNav((current) => current && { ...current, selectedDate: date });
  }, []);

  const handleClearDate = useCallback(() => {
    setTrackNav((current) => current && { executive: current.executive, parentManagerId: current.parentManagerId });
  }, []);

  const handleBackFromTrack = useCallback(() => {
    setTrackNav((current) => {
      if (current?.parentManagerId) {
        const manager = allUsers.find((item) => item.id === current.parentManagerId);
        if (manager) {
          setManagerNav(manager);
        }
      }
      return null;
    });
  }, [allUsers]);

  const handleBackFromManagerTeam = useCallback(() => {
    setManagerNav(null);
  }, []);

  return (
    <ManagerLayout
      currentPage={page}
      onNavigate={(nextPage) => {
        setTrackNav(null);
        setManagerNav(null);
        setPage(nextPage);
      }}
      onRefresh={() => void refreshRef.current()}
    >
      {trackNav ? (
        <ExecutiveTrackPage
          key={trackNav.executive.id}
          executive={trackNav.executive}
          selectedDate={trackNav.selectedDate}
          onBack={handleBackFromTrack}
          onSelectDate={handleSelectDate}
          onClearDate={handleClearDate}
          onDelete={handleDeleteExecutive}
          onExecutiveUpdated={handleExecutiveUpdated}
        />
      ) : managerNav ? (
        <ManagerTeamPage
          key={managerNav.id}
          manager={managerNav}
          executives={allUsers}
          onBack={handleBackFromManagerTeam}
          onSelectExecutive={(executive) => openExecutiveTrack(executive, managerNav.id)}
        />
      ) : page === "dashboard" ? (
        <DashboardContent
          onRegisterRefresh={handleRegisterRefresh}
          canSelectManager={canSelectManager}
          onSelectExecutive={(executive) => openExecutiveTrack(executive)}
          onSelectManager={openManagerTeam}
        />
      ) : (
        <ManageAccountsContent onRegisterRefresh={handleRegisterRefresh} />
      )}
    </ManagerLayout>
  );
}
