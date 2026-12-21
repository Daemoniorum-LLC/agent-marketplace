# Changelog

- 0.3.0: Moved into this plugin. No behaviour change.
- 0.4.0: breaker's operations surface adds careless-user and time-boundary angles, adapted from the original breaker persona. Finding format and read-only rules unchanged.
- 0.4.1: the `review-pr` description is quoted so that it parses as YAML; unquoted, the text after `#` in `"review PR #12"` was being dropped by a strict parser. The text is unchanged.
- 0.4.2: `review` and `review-pr` give every lens and breaker the absolute path of the review references, and both agents take their guidance only from that directory. They no longer search the filesystem for it, or take guidance from a copy in the repository under review or another version's cache (a copy under review is still read as the subject); a missing directory is reported, and every subagent's COULD-NOT-VERIFY line goes into the record's Could not verify.

Adapted from work by Jacob Leonard Crook. Distributed by Daemoniorum, LLC.
