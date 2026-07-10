import { VLCC_STATES } from "../config/vlccStates";

interface StateSelectProps {
  value: string;
  onChange: (value: string) => void;
  required?: boolean;
  id?: string;
}

export function StateSelect({ value, onChange, required, id }: StateSelectProps) {
  return (
    <select id={id} value={value} onChange={(e) => onChange(e.target.value)} required={required}>
      <option value="">Select state / UT</option>
      {VLCC_STATES.map((state) => (
        <option key={state} value={state}>
          {state}
        </option>
      ))}
    </select>
  );
}
