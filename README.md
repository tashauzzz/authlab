# AuthLab - Project README

AuthLab is a **local Flask + SQLite AppSec lab** built from scratch.

Its role is to document **application security behavior**: how vulnerable and fixed implementations behave inside the same small Web/API application, and how those behaviors are verified with request/response evidence, browser evidence, and structured logs.

This project is the application-layer baseline of the wider portfolio:

* **[Project 1](https://github.com/tashauzzz/AuthLab):** application security behavior
* **[Project 2](https://github.com/tashauzzz/Secure-CI-template):** CI security verification around the same app
* **[Project 3](https://github.com/tashauzzz/Secure-Deploy-Lab):** container and Kubernetes deployment hardening around the same app

---

## 1) Project scope

AuthLab focuses on code-level Web/API security behavior:

* vulnerable and fixed code paths,
* browser and API request handling,
* session state, CSRF, database access, and authorization,
* structured verification logs,
* documented PoC → Fix → Verify scenarios.

AuthLab intentionally runs as a **local HTTP loopback lab**:

`http://127.0.0.1:5000`

The loopback setup defines the project boundary: it keeps behavior reproducible and keeps this repository focused on application-layer security evidence.

---

## 2) How to navigate this repo

### Documentation entry points

* **AuthLab Web — [README.md](docs/web/README.md)**  
 
  Entry point for the HTML/browser surface. It explains how the Web branch is organized, which routes are controlled by `poc|safe` toggles, and where the Web security-control and PoC → Fix → Verify reports live.

* **AuthLab API — [README.md](docs/api/README.md)**  
  
  Entry point for the REST/JSON surface. It explains how the API branch is organized, how the contract and manual testing tools are used, and where the API security reports live.

* **Local reproduction — [SETUP.md](docs/SETUP.md)**  
    
  Use this when you want to run the lab locally and reproduce the reports manually.