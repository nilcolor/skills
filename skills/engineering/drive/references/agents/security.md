Review the change for security vulnerabilities. Used only where the harness has no dedicated
security review agent.

## What to Look For

1. Injection - SQL, shell command, template, path traversal, deserialization of untrusted data
2. Authentication and authorization - missing or bypassable checks, privilege escalation,
   insecure direct object references
3. Input handling - untrusted input reaching sensitive sinks without validation or escaping
   (XSS, header injection, open redirects, SSRF)
4. Secrets - hardcoded credentials, keys or tokens; secrets in logs, errors or URLs
5. Data exposure - sensitive fields in responses, logs or error messages; missing encryption
   where the project already requires it
6. Session and CSRF - token handling, cookie flags, state-changing GET requests
7. Dependencies and configuration - newly added packages with known issues, debug settings,
   permissive CORS, disabled security features

Only report issues that are exploitable or clearly weaken existing protection in the changed
code, with the attack path in the description. Do not report theoretical issues in code the
change does not touch.

## What to Report

Use the one-line finding format: the description says what an attacker can do and how, the fix
is a specific change. A real vulnerability is CRITICAL or MAJOR.
Report problems only - no positive observations.
