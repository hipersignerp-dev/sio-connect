ctx = run_script("SIO lib ctx").sio_ctx
if ctx["user"] == "Guest":
    frappe.throw(_("Please sign in."), frappe.AuthenticationError)
args = frappe.form_dict
SCOPE_UNITS = ctx["units"]  # None = every unit, else the units this person may see


def in_scope(u):
    return SCOPE_UNITS is None or (u in SCOPE_UNITS)


def scope_list():
    return SCOPE_UNITS or ["__none__"]

# Reported content, for SIO admins and area leaders. List (status Open / Removed / No action), or act on one:
# report + action=remove (deletes the post or board post, or takes the photo out of its album) or action=keep.
caps = ctx["caps"]
if not (caps.get("handle_feedback") or caps.get("manage_units")):
    frappe.throw(_("You are not allowed to do this."), frappe.PermissionError)
if args.get("report"):
    r = frappe.get_doc("SIO Report", args.get("report"))
    action = args.get("action")
    if action == "remove":
        if r.kind == "Post" and frappe.db.exists("SIO Post", r.target):
            for c in frappe.get_all("SIO Post Cheer", filters={"post": r.target}, pluck="name"):
                frappe.delete_doc("SIO Post Cheer", c, ignore_permissions=True)
            frappe.delete_doc("SIO Post", r.target, ignore_permissions=True)
        elif r.kind == "Board post" and frappe.db.exists("SIO Opportunity", r.target):
            frappe.db.set_value("SIO Opportunity", r.target, "status", "Closed")
        elif r.kind == "Photo" and frappe.db.exists("File", r.target):
            for t in frappe.get_all("SIO Photo Tag", filters={"photo": r.target}, pluck="name"):
                frappe.delete_doc("SIO Photo Tag", t, ignore_permissions=True)
            frappe.db.set_value("File", r.target, {"attached_to_name": None, "attached_to_doctype": None})
        status = "Removed"
    elif action == "keep":
        status = "No action"
    else:
        frappe.throw(_("Pick remove or keep."))
    # close every open report about the same thing
    for o in frappe.get_all("SIO Report", filters={"kind": r.kind, "target": r.target, "status": "Open"}, pluck="name"):
        frappe.db.set_value("SIO Report", o, {"status": status, "handled_by": ctx["user"],
                                              "handled_on": frappe.utils.now_datetime()})
    frappe.response["message"] = {"status": status}
else:
    st = args.get("status") or "Open"
    rows = frappe.get_all("SIO Report", filters={"status": st}, order_by="creation desc", limit=200,
                          fields=["name", "kind", "target", "target_member", "reporter", "reason", "details", "status",
                                  "creation"])
    for r in rows:
        r["reporter_name"] = frappe.db.get_value("SIO Member", r.reporter, "full_name")
        r["target_name"] = frappe.db.get_value("SIO Member", r.target_member, "full_name") if r.target_member else None
        preview = None
        if r.kind == "Post":
            p = frappe.db.get_value("SIO Post", r.target, ["title", "body"], as_dict=True)
            preview = ((p.title or "") + " " + (p.body or "")).strip() if p else "(already removed)"
        elif r.kind == "Board post":
            p = frappe.db.get_value("SIO Opportunity", r.target, ["title", "details", "status"], as_dict=True)
            preview = ((p.title or "") + " " + (p.details or "")).strip() if p else "(already removed)"
        elif r.kind == "Photo":
            r["photo_url"] = frappe.db.get_value("File", r.target, "file_url")
        r["preview"] = (preview or "")[:300]
    counts = {}
    for s in ("Open", "Removed", "No action"):
        counts[s] = frappe.db.count("SIO Report", {"status": s})
    frappe.response["message"] = {"rows": rows, "counts": counts}
