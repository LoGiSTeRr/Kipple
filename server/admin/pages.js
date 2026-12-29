// The two pages around the dashboard: signing in, and the empty shell the app fills (public/admin/app.js).

const head = (title, more = "") => `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>${title}</title>
<link rel="icon" href="/favicon.ico">
<link rel="stylesheet" href="/admin/app.css">${more}
</head>`;

/// `message` is always one of worker.js's own sentences, `token` always 64 hex characters.
/// `door` is the private address the page is at: only there it has the button that sends the email.
export function loginPage(message = "", { token = "", door = "" } = {}) {
  const form = token
    ? `<form method="post" action="/admin/open"><input type="hidden" name="t" value="${token}"><button class="login-btn">Sign in on this browser</button></form>`
    : door ? `<form method="post" action="${door}"><button class="login-btn">Email me a sign-in link</button></form>` : "";
  return `${head("Kipple admin")}
<body class="login">
<main>
<img src="/assets/icon.png" alt="" width="56" height="56">
<h1>Kipple <span>admin</span></h1>
${message ? `<p role="status">${message}</p>` : token ? "<p>One click and you're in.</p>" : "<p>The link goes to the owner's email.</p>"}
${form}
</main>
</body>
</html>`;
}

/// What everyone else sees at /admin.
export const privatePage = () => loginPage("This page is private.");

export const appPage = () => `${head("Analytics · Kipple admin", `\n<script src="/admin/app.js" defer></script>`)}
<body><div id="app"></div></body>
</html>`;
