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
