# Changelog

## v6

Confirmed working on a phone.

- Waits for the radio service to be ready before sending, including after a radio crash.
- Checks results, logs failures and retries them.
- Re-applies the settings if the Android phone app restarts.
- Applies only to listed carriers again (ONDO and Unitel by default), with an editable list.
- Clears the carrier settings when a listed SIM is swapped for an unlisted one.
- Refuses to install on devices other than rodin.
- Removes its saved properties and config on uninstall.

## v5

- Applied to every SIM operator.
- Handled an empty first SIM slot and SIM changes.

## v4

- ONDO and Unitel only. Confirmed working on a phone.
