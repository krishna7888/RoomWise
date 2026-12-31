'use strict';

const R = window.RoomWise;
const $ = id => document.getElementById(id);

// Keep the original V1 storage key for backward compatibility.
const key = 'roomwise-reservations-v1';

let records = [];

const message = (text, error = false) => {
  $('message').textContent = text;
  $('message').classList.toggle('error', error);
};

// Load existing V1 and V2 reservations.
try {
  const saved = JSON.parse(localStorage.getItem(key) || '[]');

  if (Array.isArray(saved)) {
    records = saved;
  } else {
    throw Error('Invalid storage');
  }

} catch {
  message('Saved reservations could not be loaded.', true);
}

// Save reservations to browser storage.
function save(next) {
  try {
    localStorage.setItem(key, JSON.stringify(next));
    records = next;
    return true;

  } catch {
    message(
      'Unable to save to this browser. Check storage settings.',
      true
    );
    return false;
  }
}

// Create dropdown options.
function option(select, value, label) {
  const o = document.createElement('option');

  o.value = value;
  o.textContent = label;

  select.append(o);
}

// Populate meeting rooms.
R.rooms.forEach(r =>
  option(
    $('room'),
    r.id,
    r.name + ' (capacity ' + r.capacity + ')'
  )
);

// Populate time slots.
R.slots.forEach(s =>
  option($('slot'), s, s)
);

// Initialize date.
$('date').min = R.today();
$('date').value = R.today();

// RoomWise V2: Update attendee input limit
// based on the selected room.
function updateAttendeeLimit() {
  const selectedRoom = R.rooms.find(
    r => r.id === $('room').value
  );

  if (selectedRoom) {
    $('attendees').max = String(selectedRoom.capacity);
  } else {
    $('attendees').removeAttribute('max');
  }
}

$('room').addEventListener('change', updateAttendeeLimit);

updateAttendeeLimit();

// Create table cell.
function cell(row, primary, secondary) {
  const td = document.createElement('td');

  td.textContent = primary;

  if (secondary) {
    const small = document.createElement('small');
    small.textContent = secondary;
    td.append(small);
  }

  row.append(td);

  return td;
}

// RoomWise V2: Display attendee count.
// Existing V1 reservations have no attendee field.
function attendeeDisplay(record) {
  if (
    !Object.prototype.hasOwnProperty.call(
      record,
      'attendees'
    ) ||
    record.attendees === null ||
    record.attendees === undefined
  ) {
    return 'Not recorded';
  }

  return String(record.attendees);
}

// Render reservation table.
function render() {

  const t = R.totals(records);

  Object.keys(t).forEach(
    k => $(k).textContent = t[k]
  );

  const filter = $('filter').value;

  const visible = records
    .filter(r => filter === 'all' || r.status === filter)
    .slice()
    .reverse();

  $('records').replaceChildren();

  $('empty').hidden = visible.length !== 0;

  for (const r of visible) {

    const row = document.createElement('tr');

    // Purpose and room
    cell(
      row,
      r.purpose,
      R.rooms.find(x => x.id === r.room)?.name || r.room
    );

    // Date and time slot
    cell(row, r.date, r.slot);

    // RoomWise V2: Attendee count
    cell(row, attendeeDisplay(r));

    // Reservation status
    const td = cell(row, '');

    const tag = document.createElement('span');

    tag.className = 'status ' + r.status;

    tag.textContent =
      r.status === 'active' ? 'Active' : 'Cancelled';

    td.append(tag);

    // Cancellation action
    const act = cell(row, '');

    if (r.status === 'active') {

      const b = document.createElement('button');

      b.type = 'button';
      b.className = 'cancel';
      b.textContent = 'Cancel';

      b.setAttribute(
        'aria-label',
        'Cancel ' + r.purpose
      );

      b.addEventListener('click', () => {

        try {
          if (save(R.cancel(records, r.id))) {
            message('Reservation cancelled.');
            render();
          }

        } catch (e) {
          message(e.message, true);
        }

      });

      act.append(b);

    } else {
      act.textContent = '—';
    }

    $('records').append(row);
  }
}

// Generate unique reservation ID.
function uniqueId() {
  return globalThis.crypto?.randomUUID?.() ||
    Date.now().toString(36) +
    '-' +
    Math.random().toString(36).slice(2);
}

// Handle reservation submission.
$('booking-form').addEventListener('submit', e => {

  e.preventDefault();

  try {

    // RoomWise V2: Include attendee count.
    const input = {
      purpose: $('purpose').value,
      room: $('room').value,
      attendees: $('attendees').value,
      date: $('date').value,
      slot: $('slot').value
    };

    const next = R.reserve(
      records,
      input,
      uniqueId()
    );

    if (save(next)) {

      $('purpose').value = '';
      $('attendees').value = '';

      message('Reservation created.');

      render();
    }

  } catch (err) {
    message(err.message, true);
  }

});

// Filter reservations.
$('filter').addEventListener('change', render);

// Display deployed application version.
fetch('version.json', { cache: 'no-store' })
  .then(r => {
    if (!r.ok) {
      throw Error('Version unavailable');
    }

    return r.json();
  })
  .then(v => {
    $('version').textContent =
      v.version + ' / ' + v.commit.slice(0, 12);
  })
  .catch(() => {
    $('version').textContent = 'Version unavailable';
  });

// Initial render.
render();