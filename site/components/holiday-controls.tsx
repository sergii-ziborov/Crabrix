export function HolidayControls() {
  return (
    <label className="season-control">
      <span aria-hidden="true">✦</span>
      <select data-season-select aria-label="Holiday appearance" defaultValue="calendar">
        <option value="calendar">By calendar</option>
        <option value="off">No decorations</option>
        <option value="snow">First Snow</option>
        <option value="night">New Year Night</option>
      </select>
    </label>
  );
}
