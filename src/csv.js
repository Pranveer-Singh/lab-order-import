// Turns CSV text into rows of { lineNo, values }.
// Handles quoted values, commas and line breaks inside quotes, and "" for a quote.
export function parseCsv(text) {
  const rows = [];
  let values = [];
  let value = '';
  let inQuotes = false;
  let lineNo = 1;
  let rowStart = 1;

  const endRow = () => {
    values.push(value);
    // A line with nothing on it is not a row.
    if (values.length > 1 || values[0].trim() !== '') {
      rows.push({ lineNo: rowStart, values });
    }
    values = [];
    value = '';
  };

  const clean = text.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');

  for (let i = 0; i < clean.length; i++) {
    const char = clean[i];
    if (char === '\n') lineNo++;

    if (inQuotes) {
      if (char === '"' && clean[i + 1] === '"') {
        value += '"';
        i++;
      } else if (char === '"') {
        inQuotes = false;
      } else {
        value += char;
      }
    } else if (char === '"') {
      inQuotes = true;
    } else if (char === ',') {
      values.push(value);
      value = '';
    } else if (char === '\n') {
      endRow();
      rowStart = lineNo;
    } else {
      value += char;
    }
  }

  if (inQuotes) throw new Error(`Quote opened near line ${rowStart} is never closed`);
  endRow();
  return rows;
}
