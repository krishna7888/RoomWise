'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');

const R = require('../site/logic.js');

// RoomWise V2: Valid attendee count added to existing test input.
const input = {
  purpose: 'Sprint planning',
  room: 'cedar',
  attendees: 4,
  date: '2030-05-20',
  slot: R.slots[0]
};

const min = '2030-05-20';

// =====================================
// Test 1: Create reservation
// =====================================

test('creates an active reservation with an immutable input list', () => {

  const old = [];

  const next = R.reserve(old, input, '1', min);

  assert.equal(old.length, 0);
  assert.equal(next[0].status, 'active');
  assert.equal(next[0].purpose, 'Sprint planning');

});

// =====================================
// Test 2: Prevent duplicate bookings
// =====================================

test('rejects duplicate active room/date/slot', () => {

  const records = R.reserve([], input, '1', min);

  assert.throws(
    () => R.reserve(records, input, '2', min),
    /already reserved/
  );

});

// =====================================
// Test 3: Allow different rooms
// =====================================

test('allows a different room in the same slot', () => {

  const records = R.reserve([], input, '1', min);

  const next = R.reserve(
    records,
    { ...input, room: 'oak' },
    '2',
    min
  );

  assert.equal(next.length, 2);

});

// =====================================
// Test 4: Cancel and rebook
// =====================================

test('cancels and permits rebooking without deleting history', () => {

  const records = R.cancel(
    R.reserve([], input, '1', min),
    '1'
  );

  const next = R.reserve(
    records,
    input,
    '2',
    min
  );

  assert.deepEqual(
    R.totals(next),
    {
      total: 2,
      active: 1,
      cancelled: 1
    }
  );

});

// =====================================
// Test 5: Validate booking inputs
// =====================================

test('requires purpose, valid room and time', () => {

  const invalidInputs = [
    { purpose: ' ' },
    { room: 'unknown' },
    { slot: '99:00' }
  ];

  for (const invalid of invalidInputs) {

    assert.throws(
      () => R.reserve(
        [],
        { ...input, ...invalid },
        '1',
        min
      )
    );

  }

});

// =====================================
// Test 6: Validate booking dates
// =====================================

test('rejects invalid calendar date and past date', () => {

  const invalidDates = [
    '2030-02-30',
    '2030-05-19'
  ];

  for (const date of invalidDates) {

    assert.throws(
      () => R.reserve(
        [],
        { ...input, date },
        '1',
        min
      ),
      /date/
    );

  }

});

// =====================================
// Test 7: Validate cancellation
// =====================================

test('rejects cancelling unknown and already cancelled reservations', () => {

  assert.throws(
    () => R.cancel([], 'x')
  );

  const records = R.cancel(
    R.reserve([], input, '1', min),
    '1'
  );

  assert.throws(
    () => R.cancel(records, '1')
  );

});

// =====================================
// RoomWise V2 Tests
// =====================================

// Test 8: Valid attendee counts
test('V2 accepts valid attendee counts', () => {

  const cases = [
    { room: 'cedar', attendees: 4 },
    { room: 'maple', attendees: 8 },
    { room: 'oak', attendees: 15 }
  ];

  for (const c of cases) {

    const records = R.reserve(
      [],
      { ...input, ...c },
      '1',
      min
    );

    assert.equal(records[0].attendees, c.attendees);

  }

});

// Test 9: Maximum room capacities
test('V2 accepts exact room capacities', () => {

  const cases = [
    { room: 'cedar', attendees: 6 },
    { room: 'maple', attendees: 12 },
    { room: 'oak', attendees: 20 }
  ];

  for (const c of cases) {

    const records = R.reserve(
      [],
      { ...input, ...c },
      '1',
      min
    );

    assert.equal(records[0].attendees, c.attendees);

  }

});

// Test 10: Reject overcapacity
test('V2 rejects attendee counts exceeding room capacity', () => {

  const cases = [
    { room: 'cedar', attendees: 7 },
    { room: 'maple', attendees: 13 },
    { room: 'oak', attendees: 21 }
  ];

  for (const c of cases) {

    assert.throws(
      () => R.reserve(
        [],
        { ...input, ...c },
        '1',
        min
      ),
      /capacity/
    );

  }

});

// Test 11: Reject invalid attendee counts
test('V2 rejects missing and invalid attendee counts', () => {

  const invalidCounts = [
    undefined,
    null,
    '',
    0,
    -1,
    1.5,
    '2.5',
    'abc'
  ];

  for (const attendees of invalidCounts) {

    assert.throws(
      () => R.reserve(
        [],
        { ...input, attendees },
        '1',
        min
      )
    );

  }

});

// Test 12: Preserve V1 reservation records
test('V2 preserves existing V1 reservations', () => {

  const oldRecord = {
    id: 'v1-booking',
    purpose: 'Old meeting',
    room: 'cedar',
    date: '2030-05-20',
    slot: R.slots[0],
    status: 'active'
  };

  const records = [oldRecord];

  const next = R.reserve(
    records,
    {
      ...input,
      room: 'maple',
      attendees: 5
    },
    'v2-booking',
    min
  );

  assert.equal(next.length, 2);

  // Original V1 record remains unchanged.
  assert.deepEqual(next[0], oldRecord);

  // V1 record has no attendee count.
  assert.equal(next[0].attendees, undefined);

  // New V2 record stores attendee count.
  assert.equal(next[1].attendees, 5);

});

// Temporary test for RoomWise V2 CI failure demonstration.
// This deliberately expects an invalid Cedar booking to succeed.
// Remove this incorrect expectation after capturing failure evidence.

test('V2 CI failure demonstration - Cedar overcapacity', () => {

  const records = R.reserve(
    [],
    { ...input, room: 'cedar', attendees: 7 },
    'demo-failure',
    min
  );

  assert.equal(records[0].attendees, 7);

});