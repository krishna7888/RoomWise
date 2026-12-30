# RoomWise V1 Rollback Rehearsal

## Purpose

Validate the RoomWise V1 deployment and rollback process.

## Test Plan

1. Preserve the existing working V1 release.
2. Deploy a second V1 release using GitHub Actions.
3. Verify the new release is healthy.
4. Roll back to the previous release.
5. Verify application availability and version information.

## Application Changes

No frontend functionality has been modified.

This documentation-only change is used to trigger a controlled deployment for rollback testing.

## Status

Rollback rehearsal pending.