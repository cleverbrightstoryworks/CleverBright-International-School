import test from "node:test";
import assert from "node:assert/strict";
import { isValidEnrollmentDate } from "../lib/student-enrollment-date.ts";

test("accepts valid ISO calendar dates", () => {
  for (const value of ["0001-01-01", "0099-12-31", "2027-01-01", "2024-02-29", "2000-02-29", "2027-12-31"]) {
    assert.equal(isValidEnrollmentDate(value), true, value);
  }
});

test("rejects impossible calendar dates", () => {
  for (const value of ["2027-02-29", "2025-02-29", "2027-04-31", "2027-13-01", "2027-00-10", "2027-01-00"]) {
    assert.equal(isValidEnrollmentDate(value), false, value);
  }
});

test("rejects malformed and non-four-digit-year values", () => {
  for (const value of ["", "2027-1-01", "27-01-01", "2027/01/01", "2027-01-01T00:00:00Z", "0000-01-01"]) {
    assert.equal(isValidEnrollmentDate(value), false, value);
  }
});
