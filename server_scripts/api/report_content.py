# Report a post, photo, board post or person to the area admins (Google Play requires this for shared content).
# kind: Post / Photo / Board post / Member; target: its id; reason; details (optional).
m = ctx["member"]
if not m:
    frappe.throw(_("Your student record is not set up yet."))
kind = args.get("kind") or ""
target = (args.get("target") or "").strip()
reason = args.get("reason") or "Something else"
if kind not in ("Post", "Photo", "Board post", "Member") or not target:
    frappe.throw(_("Nothing to report."))
reasons = ["Inappropriate or offensive", "Bullying or harassment", "Nudity or sexual content", "Violence",
           "Spam or fake", "Something else"]
if reason not in reasons:
    reason = "Something else"
who = None
if kind == "Post":
    who = frappe.db.get_value("SIO Post", target, "member")
elif kind == "Board post":
    who = frappe.db.get_value("SIO Opportunity", target, "posted_by")
elif kind == "Member":
    who = target if frappe.db.exists("SIO Member", target) else None
elif kind == "Photo":
    if not frappe.db.exists("File", target):
        frappe.throw(_("Photo not found."))
if kind != "Photo" and not who:
    frappe.throw(_("Not found. It may have been removed already."))
if who == m.name:
    frappe.throw(_("You can't report yourself."))
if frappe.db.exists("SIO Report", {"reporter": m.name, "kind": kind, "target": target, "status": "Open"}):
    frappe.response["message"] = {"reported": 1, "already": 1}
else:
    frappe.get_doc({"doctype": "SIO Report", "reporter": m.name, "kind": kind, "target": target,
                    "target_member": who, "reason": reason,
                    "details": (args.get("details") or "").strip()[:1000] or None}).insert(ignore_permissions=True)
    frappe.response["message"] = {"reported": 1}
