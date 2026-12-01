ctx = run_script("SIO lib ctx").sio_ctx
if ctx["user"] == "Guest":
    frappe.throw(_("Please sign in."), frappe.AuthenticationError)
args = frappe.form_dict
SCOPE_UNITS = ctx["units"]  # None = every unit, else the units this person may see


def in_scope(u):
    return SCOPE_UNITS is None or (u in SCOPE_UNITS)


def scope_list():
    return SCOPE_UNITS or ["__none__"]

# The people I have blocked, to unblock them from Settings.
m = ctx["member"]
out = []
if m:
    for b in frappe.get_all("SIO Block", filters={"member": m.name}, fields=["blocked", "creation"],
                            order_by="creation desc"):
        p = frappe.db.get_value("SIO Member", b.blocked, ["name", "full_name", "username", "photo", "unit"], as_dict=True)
        if p:
            out.append({"member": p.name, "full_name": p.full_name, "username": p.username, "photo": p.photo,
                        "unit": p.unit, "since": b.creation})
frappe.response["message"] = out
