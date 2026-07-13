import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { LoadingSpinner } from "../components/LoadingSpinner";
import { ManagerLayout, type ManagerPage } from "../components/ManagerLayout";
import { ExecutiveTable } from "../components/ManagerComponents";
import { ExecutiveTrackPage } from "../pages/ExecutiveTrackPage";
import { ManageAccountsPage } from "../pages/ManageAccountsPage";
import type { Executive } from "../types";

interface ExecutiveTrackNav {
  executive: Executive;
  selectedDate?: string;
}

interface DashboardContentProps {
  onRegisterRefresh: (refresh: () => void) => void;
  canSelectManager: boolean;
  isManager: boolean;
  onSelectExecutive: (executive: Executive) => void;
}

function DashboardContent({
  onRegisterRefresh,
  canSelectManager,
  isManager,
  onSelectExecutive,
}: DashboardContentProps) {
  const { accessToken } = useAuth();
  const [executives, setExecutives] = useState<Executive[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [roleFilter, setRoleFilter] = useState<"executive" | "manager">("executive");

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

  const directoryUsers = useMemo(
    () => executives.filter((user) => user.role !== "super_admin"),
    [executives],
  );

  const directoryStats = useMemo(() => {
    const executiveAccounts = directoryUsers.filter((account) => account.role === "executive");
    const managerAccounts = directoryUsers.filter((account) => account.role === "manager");
    const active = executiveAccounts.filter((account) => account.is_active).length;
    return {
      executives: executiveAccounts.length,
      managers: managerAccounts.length,
      active,
      inactive: executiveAccounts.length - active,
    };
  }, [directoryUsers]);

  const roleFilteredUsers = useMemo(
    () => directoryUsers.filter((account) => account.role === roleFilter),
    [directoryUsers, roleFilter],
  );

  const filteredExecutives = useMemo(() => {
    const query = search.trim().toLowerCase();
    if (!query) return roleFilteredUsers;
    return roleFilteredUsers.filter((executive) =>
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
  }, [roleFilteredUsers, search]);

  const fieldTeam = useMemo(
    () => directoryUsers.filter((user) => user.role === "executive"),
    [directoryUsers],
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
          <span className="stat-label">{isManager ? "Assigned Executives" : "Total Executives"}</span>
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

      <section className="panel glass-card animate-in manage-panel">
        {canSelectManager ? (
          <div className="manage-role-tabs" role="tablist" aria-label="User directory type">
            <button
              type="button"
              role="tab"
              aria-selected={roleFilter === "executive"}
              className={`manage-role-tab ${roleFilter === "executive" ? "is-active" : ""}`}
              onClick={() => setRoleFilter("executive")}
            >
              <span>Executives</span>
              <strong>{directoryStats.executives}</strong>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={roleFilter === "manager"}
              className={`manage-role-tab ${roleFilter === "manager" ? "is-active" : ""}`}
              onClick={() => setRoleFilter("manager")}
            >
              <span>Managers</span>
              <strong>{directoryStats.managers}</strong>
            </button>
          </div>
        ) : (
          <div className="manage-role-tabs manage-role-tabs--single">
            <div className="manage-role-tab is-active" aria-current="page">
              <span>{isManager ? "Assigned Executives" : "Executives"}</span>
              <strong>{directoryStats.executives}</strong>
            </div>
          </div>
        )}

        <div className="panel-header panel-header--directory">
          <div>
            <h2>{isManager ? "My Team" : "User Directory"}</h2>
            <p className="panel-subtitle">
              {isManager
                ? "Executives assigned to you. Click a row to view their activity and track details."
                : canSelectManager
                  ? roleFilter === "executive"
                    ? "Click an executive to open their profile and assign managers there."
                    : "Manager accounts in the portal. Assign executives from each executive's profile."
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

        {loading && <LoadingSpinner label="Loading user directory..." />}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}
        {!loading && !error && (
          <ExecutiveTable
            executives={filteredExecutives}
            totalCount={roleFilteredUsers.length}
            onSelectExecutive={onSelectExecutive}
            hideCreateAction
            showStatusColumn={roleFilter === "executive" || isManager}
            showAssignedManagersColumn={!isManager}
            emptyLabel={
              isManager
                ? "No executives assigned to you yet"
                : roleFilter === "manager"
                  ? "No managers yet"
                  : "No executives yet"
            }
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
  const [trackNav, setTrackNav] = useState<ExecutiveTrackNav | null>(null);
  const refreshRef = useRef<() => void>(() => {});

  const canSelectManager = user?.role === "super_admin";
  const isManager = user?.role === "manager";

  const loadDirectoryUsers = useCallback(async () => {
    if (!accessToken) return;
    try {
      const response = await api.listExecutives(accessToken);
      setAllUsers((response.data ?? []).filter((item) => item.role !== "super_admin"));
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

  const openExecutiveTrack = useCallback((executive: Executive) => {
    setTrackNav({ executive });
    setPage("dashboard");
  }, []);

  const handleDeleteExecutive = useCallback(
    async (executive: Executive) => {
      if (!accessToken) return;
      await api.deleteUser(accessToken, executive.id);
      setTrackNav(null);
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
    setTrackNav((current) => current && { executive: current.executive });
  }, []);

  const handleBackFromTrack = useCallback(() => {
    setTrackNav(null);
  }, []);

  const managers = useMemo(
    () => allUsers.filter((user) => user.role === "manager"),
    [allUsers],
  );

  const handleManagerAssignmentChange = useCallback(async () => {
    await loadDirectoryUsers();
  }, [loadDirectoryUsers]);

  return (
    <ManagerLayout
      currentPage={page}
      onNavigate={(nextPage) => {
        setTrackNav(null);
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
          managers={managers}
          canAssignManagers={canSelectManager}
          canDeleteAccount={canSelectManager}
          onAssignmentChange={canSelectManager ? () => void handleManagerAssignmentChange() : undefined}
        />
      ) : page === "dashboard" ? (
        <DashboardContent
          onRegisterRefresh={handleRegisterRefresh}
          canSelectManager={canSelectManager}
          isManager={isManager}
          onSelectExecutive={(executive) => openExecutiveTrack(executive)}
        />
      ) : (
        <ManageAccountsContent onRegisterRefresh={handleRegisterRefresh} />
      )}
    </ManagerLayout>
  );
}
