# CleverBright International School

Public school website concept and the foundation for a connected, role-based school management portal, developed by CleverBright StoryWorks.

## Explore the demonstration

- [School website](./index.html)
- [Secure portal login and demo activation](./portal-access.html)
- [Authenticated role-based workspace](./portal-home.html)\n- [Interactive school portal preview](./portal-preview.html)
- [Product experience standard](./docs/PRODUCT-EXPERIENCE-STANDARD.md)
- [Product requirements](./docs/PRODUCT-REQUIREMENTS.md)
- [Database and permission architecture](./docs/DATABASE-AND-PERMISSION-ARCHITECTURE.md)
- [Demo access and usage analytics](./docs/DEMO-ACCESS-AND-USAGE-ANALYTICS.md)
- [Secure portal integration guide](./docs/PORTAL-INTEGRATION.md)

## Current implementation status

The public school website is a fictional demonstration. The portal preview is an interactive, front-end concept with role-specific sample screens and fictional data. Its buttons illustrate intended workflows; they do not yet perform authenticated database operations.

The secure portal access page now supports Supabase sign-in, invitation-link password setup, and role-specific demo-code redemption through the CleverBright Control Centre. A separate authenticated workspace landing page loads the participant's verified workspace and role-specific module shell. Its public configuration is a template until the project URL, publishable key, and deployed Control Centre URL are supplied. The operational role dashboards and school data workflows are not yet connected. Real school records must not be used until server-side role enforcement, tenant isolation, operational workflows, audit logging, backups and security testing are complete.

## Product principle

This project is not intended to be a decorative website plus a list of features. It is being developed as a connected school experience: help families discover and enquire about the school, then help authorised school users manage admissions, academics, attendance, finance, communication and reporting through role-appropriate workflows.

All sample people, records, figures and school details in the demonstration are fictional. Do not use this demo to submit real student or financial information.
