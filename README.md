# CleverBright International School

Public school website concept and the foundation for a connected, role-based school management portal, developed by CleverBright StoryWorks.

## Explore the demonstration

- [School website](./index.html)
- [Secure portal login and demo activation](./portal-access.html)
- [Authenticated role-based workspace](./portal-home.html)
- [Interactive school portal preview](./portal-preview.html)
- [Product experience standard](./docs/PRODUCT-EXPERIENCE-STANDARD.md)
- [Product requirements](./docs/PRODUCT-REQUIREMENTS.md)
- [Database and permission architecture](./docs/DATABASE-AND-PERMISSION-ARCHITECTURE.md)
- [Demo access and usage analytics](./docs/DEMO-ACCESS-AND-USAGE-ANALYTICS.md)
- [Secure portal integration guide](./docs/PORTAL-INTEGRATION.md)

## Current implementation status

The public school website is a fictional demonstration. The portal preview is an interactive, front-end concept with role-specific sample screens and fictional data. Its buttons illustrate intended workflows; they do not yet perform authenticated database operations.

The secure portal access page is connected to the current Supabase project and deployed CleverBright Control Centre. It supports sign-in, invitation-link password setup, and role-specific demo-code redemption. The server derives the role from the invitation bound to the signed-in account and checks the account email; participants cannot choose their own role. A separate authenticated workspace landing page loads only the participant's verified active assignments. The role-specific module cards are still a demonstration shell: operational school data workflows, write operations, complete audit coverage, automated tenant-isolation tests, backup restoration and final security testing remain outstanding. Do not enter real student, staff or financial records.

## Product principle

This project is not intended to be a decorative website plus a list of features. It is being developed as a connected school experience: help families discover and enquire about the school, then help authorised school users manage admissions, academics, attendance, finance, communication and reporting through role-appropriate workflows.

All sample people, records, figures and school details in the demonstration are fictional. Do not use this demo to submit real student or financial information.
