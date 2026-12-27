(() => {
  "use strict";
  const config = window.CB_PORTAL_CONFIG || {};
  const $ = (id) => document.getElementById(id);
  const roleLabels = {
    proprietor:"Proprietor",administrator:"Administrator",principal:"Principal",
    teacher:"Teacher",accountant:"Accountant",admissions_officer:"Admissions Officer",
    parent_guardian:"Parent / Guardian",student:"Student",librarian:"Librarian"
  };
  const modules = {
    proprietor:[["Institution overview","Governance, performance and school-wide indicators."],["Finance overview","High-level fee and financial reporting."],["Leadership reports","Approved institutional reports and trends."],["Campus & divisions","Oversight across Nursery, Primary and Secondary." ]],
    administrator:[["School operations","Institution setup, calendars and daily administration."],["People & access","Staff records and authorised user administration."],["Admissions","Application processing and enrolment workflow."],["School configuration","Campuses, divisions, classes and academic years."]],
    principal:[["Academic overview","Learning progress and division-level summaries."],["Attendance","Attendance monitoring for assigned scope."],["Results & assessments","Assessment oversight and result moderation."],["Staff assignments","Teacher and class coordination."]],
    teacher:[["My classes","Assigned classes and subject groups."],["Attendance register","Attendance workflow for assigned learners."],["Assessments","Create and manage classroom assessments."],["Learning records","Assignments, feedback and permitted results."]],
    accountant:[["Fee ledger","Approved fee schedules and learner balances."],["Invoices & payments","Invoice and payment reconciliation workflow."],["Collections","Collection summaries and outstanding balances."],["Finance reports","Authorised financial reports."]],
    admissions_officer:[["Applications","Review assigned admission applications."],["Assessment schedule","Coordinate entrance assessment workflow."],["Applicant review","Track required information and review status."],["Admission decisions","Prepare decisions for authorised approval."]],
    parent_guardian:[["My children","Verified children linked to this account."],["Attendance & notices","Attendance and approved school notices."],["Results","Published results for linked children."],["Fees & payments","Approved invoices and payment information."]],
    student:[["My timetable","Personal class timetable and learning schedule."],["Assignments","Assignments and submission workflow."],["My results","Published results and academic progress."],["Library","Library catalogue and borrowing status."]],
    librarian:[["Catalogue","Library books and learning resources."],["Loans","Current book loans and due dates."],["Returns","Book return and circulation workflow."],["Library reports","Catalogue and circulation summaries."]]
  };

  function escapeText(value) {
    return String(value ?? "").replace(/[&<>"']/g, (ch) => ({
      "&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"
    })[ch]);
  }
  function renderModules(role) {
    const items = modules[role] || [];
    $("module-grid").innerHTML = items.map(([title,description]) =>
      '<article class="module-card"><span class="module-icon">◇</span><h3>' +
      escapeText(title) + '</h3><p>' + escapeText(description) +
      '</p><span class="module-status">Module connection in progress</span></article>'
    ).join("");
  }
  function showError(text) {
    $("workspace-name").textContent = "Workspace unavailable";
    $("workspace-description").textContent = text;
    $("role-chip").textContent = "Access not verified";
    $("module-grid").innerHTML = "";
    $("workspace-notice").textContent = text;
  }

  async function start() {
    if (!config.supabaseUrl || !config.supabasePublishableKey || !config.controlCentreUrl || !window.supabase?.createClient) {
      showError("Portal configuration is incomplete. Please return later.");
      return;
    }
    const client = window.supabase.createClient(config.supabaseUrl, config.supabasePublishableKey, {
      auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}
    });
    const { data, error } = await client.auth.getSession();
    if (error || !data.session?.access_token) {
      window.location.replace("portal-access.html");
      return;
    }
    $("account-email").textContent = data.session.user.email || "Signed-in participant";
    const response = await fetch(config.controlCentreUrl.replace(/\/$/, "") + "/api/demo/session", {
      headers:{"Authorization":"Bearer " + data.session.access_token}
    });
    const payload = await response.json();
    if (!response.ok) {
      if (response.status === 401) {
        await client.auth.signOut();
        window.location.replace("portal-access.html");
        return;
      }
      showError(payload.error || "Your assigned workspace could not be loaded.");
      return;
    }
    const workspaces = payload.workspaces || [];
    if (!workspaces.length) {
      showError("This account has no active demo workspace. Redeem the role-specific access code sent with your invitation.");
      return;
    }
    const selected = workspaces[0];
    const role = selected.role_key;
    $("workspace-name").textContent = selected.workspace.name;
    $("workspace-description").textContent = "Your access is verified for this isolated demonstration workspace.";
    $("role-chip").textContent = roleLabels[role] || role;
    renderModules(role);
    $("workspace-notice").textContent = "Identity and workspace membership verified by the CleverBright Control Centre. The module cards are a role-specific product shell; their school data operations are not connected yet.";
    if (workspaces.length > 1) {
      $("workspace-list").hidden = false;
      $("workspace-list").textContent = workspaces.length + " active role/workspace assignments are linked to this account. This page currently opens the first assignment.";
    }
  }

  $("sign-out").addEventListener("click", async () => {
    if (config.supabaseUrl && config.supabasePublishableKey && window.supabase?.createClient) {
      const client = window.supabase.createClient(config.supabaseUrl, config.supabasePublishableKey);
      await client.auth.signOut();
    }
    window.location.replace("portal-access.html");
  });

  start().catch(() => showError("A temporary error occurred while loading your workspace."));
})();
