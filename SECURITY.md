# Security policy

This project changes Windows settings, so safety bugs matter to us.

## Report a vulnerability

Please **don't open a public issue** for security problems. Use GitHub's private reporting instead: **Security → Report a vulnerability** on this repository.

Report things like:
- A script that can change the system without the user's approval.
- A way to make the skill skip the restore point or the backups.
- A way to leak personal data out of the local `output/` folder.
- Any path that could leave a PC unbootable.

We'll answer as soon as we can and credit you in the fix, unless you'd rather stay anonymous.

## Design guarantees

These are the rules in [AGENTS.md](AGENTS.md):
- The scan is read-only.
- Nothing is applied without approval.
- A restore point is always created first.
- Security features, services in bulk, BIOS/firmware, and CPU/chipset drivers are never touched.
