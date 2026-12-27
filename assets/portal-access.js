(() => {
  "use strict";
  const config = window.CB_PORTAL_CONFIG || {};
  const $ = (id) => document.getElementById(id);
  const configReady = Boolean(
    config.supabaseUrl &&
    config.supabasePublishableKey &&
    config.controlCentreUrl &&
    window.supabase?.createClient
  );
  const warning = $("config-warning");
  const status = $("status-message");
  const signedOut = $("signed-out-panel");
  const signedIn = $("signed-in-panel");
  const activationResult = $("activation-result");
  let client = null;
  let currentSession = null;

  function message(text, kind = "info") {
    status.textContent = text;
    status.className = "notice " + kind;
    status.hidden = !text;
  }

  function setBusy(form, busy, label) {
    const button = form.querySelector('button[type="submit"]');
    if (!button) return;
    if (busy) {
      button.dataset.originalLabel = button.textContent;
      button.textContent = label || "Please wait...";
      button.disabled = true;
    } else {
      button.textContent = button.dataset.originalLabel || button.textContent;
      button.disabled = false;
    }
  }

  function renderSession(session) {
    currentSession = session;
    const active = Boolean(session?.access_token && session?.user);
    signedOut.hidden = active;
    signedIn.hidden = !active;
    if (active) $("signed-in-email").textContent = session.user.email || "Signed-in participant";
  }

  if (!configReady) {
    warning.hidden = false;
    $("sign-in-form").querySelector("button").disabled = true;
    $("redeem-form").querySelector("button").disabled = true;
    return;
  }

  client = window.supabase.createClient(config.supabaseUrl, config.supabasePublishableKey, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
  });

  client.auth.getSession().then(({ data, error }) => {
    if (error) message("Could not restore your sign-in session. Please sign in again.", "error");
    renderSession(data?.session || null);
  });

  client.auth.onAuthStateChange((_event, session) => renderSession(session));

  $("sign-in-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    setBusy(form, true, "Signing in...");
    message("");
    try {
      const { data, error } = await client.auth.signInWithPassword({
        email: $("email").value.trim(),
        password: $("password").value
      });
      if (error) throw error;
      renderSession(data.session);
      message("You are signed in. Redeem the role-specific code supplied for this invitation.", "success");
    } catch (error) {
      message(error.message || "Sign-in failed. Check your email and password.", "error");
    } finally {
      setBusy(form, false);
    }
  });

  $("password-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const form = event.currentTarget;
    const password = $("new-password").value;
    if (password.length < 8) {
      message("Choose a password with at least 8 characters.", "error");
      return;
    }
    setBusy(form, true, "Saving...");
    try {
      const { error } = await client.auth.updateUser({ password });
      if (error) throw error;
      $("new-password").value = "";
      message("Your password has been saved.", "success");
    } catch (error) {
      message(error.message || "Your password could not be saved.", "error");
    } finally {
      setBusy(form, false);
    }
  });

  $("redeem-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    if (!currentSession?.access_token) {
      message("Sign in before activating your demo access.", "error");
      return;
    }
    const form = event.currentTarget;
    setBusy(form, true, "Verifying code...");
    message("");
    activationResult.hidden = true;
    try {
      const response = await fetch(config.controlCentreUrl.replace(/\/$/, "") + "/api/demo/redeem", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer " + currentSession.access_token
        },
        body: JSON.stringify({
          code: $("access-code").value.trim().toUpperCase(),
          role_key: $("role-key").value
        })
      });
      const result = await response.json();
      if (!response.ok) throw new Error(result.error || "This access code could not be activated.");
      const activation = result.activation || {};
      $("activation-summary").textContent =
        "Role: " + (activation.role_key || $("role-key").value.replaceAll("_", " ")) +
        " · Workspace reference: " + (activation.institution_id || "verified");
      $("access-code").value = "";
      activationResult.hidden = false;
      message(result.message || "Your access has been activated.", "success");
    } catch (error) {
      message(error.message || "Could not contact the access service. Try again later.", "error");
    } finally {
      setBusy(form, false);
    }
  });

  $("sign-out").addEventListener("click", async () => {
    const { error } = await client.auth.signOut();
    if (error) message(error.message || "Sign-out failed.", "error");
    else {
      renderSession(null);
      activationResult.hidden = true;
      $("access-code").value = "";
      $("role-key").value = "";
      message("You have signed out.", "success");
    }
  });
})();
