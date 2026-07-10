export type UserRole = "super_admin" | "manager" | "executive";

export interface UserProfile {
  id: string;
  employee_id: string;
  full_name: string;
  email: string;
  role: UserRole;
  department?: string | null;
  designation?: string | null;
  state?: string | null;
  work_location?: string | null;
  is_active: boolean;
  last_login?: string | null;
  last_logout?: string | null;
}

export interface Executive extends UserProfile {
  phone?: string | null;
  manager_id?: string | null;
  manager_name?: string | null;
  checkin_time?: string | null;
  checkout_time?: string | null;
  is_checked_in: boolean;
  created_at: string;
}

export interface UserActivityItem {
  id: string;
  activity_type: "login" | "logout" | "check_in" | "check_out" | "location";
  place_name?: string | null;
  occurred_at: string;
  latitude?: number | null;
  longitude?: number | null;
}

export interface AttendanceRoutePlace {
  id: string;
  latitude: number;
  longitude: number;
  place_name?: string | null;
  source: "check_in" | "track" | "check_out" | string;
  recorded_at: string;
}

export interface CheckInItem {
  id: string;
  checkin_time: string;
  checkout_time?: string | null;
  latitude?: number | null;
  longitude?: number | null;
  checkout_latitude?: number | null;
  checkout_longitude?: number | null;
  checkin_place?: string | null;
  checkout_place?: string | null;
  route_places?: AttendanceRoutePlace[];
}

export interface UserTrack {
  user: Executive;
  activities: UserActivityItem[];
  checkins: CheckInItem[];
  route_places?: AttendanceRoutePlace[];
  half_hour_places?: AttendanceRoutePlace[];
  filter_date?: string | null;
}

export interface ActivityDaySummary {
  date: string;
  activity_count: number;
  has_check_in: boolean;
  has_check_out: boolean;
  checkin_time?: string | null;
  checkout_time?: string | null;
  checkin_place?: string | null;
  checkout_place?: string | null;
}

export interface UserActivitySummary {
  user: Executive;
  days: ActivityDaySummary[];
  from_date: string;
  to_date: string;
}

export interface TokenPair {
  access_token: string;
  refresh_token: string;
  token_type: string;
}

export interface LoginResponse extends TokenPair {
  user: UserProfile;
}

export interface ApiListResponse<T> {
  success: boolean;
  message: string;
  data: T;
}

export interface UpdateUserPayload {
  full_name?: string;
  email?: string;
  phone?: string;
  department?: string;
  designation?: string;
  state?: string;
  work_location?: string;
  manager_id?: string | null;
  is_active?: boolean;
  password?: string;
}

export interface CreateUserPayload {
  employee_id: string;
  full_name: string;
  email: string;
  password: string;
  role: "executive" | "manager";
  department?: string;
  designation?: string;
  phone?: string;
  state?: string;
  work_location?: string;
  manager_id?: string;
}
