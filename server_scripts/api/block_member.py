# Block (block=1) or unblock (block=0) a person. Blocking also ends the friendship or any pending request,
# and from then on neither sees the other's posts, board posts or tagged photos, and neither can send
# the other a friend request or a nudge.
m = ctx["member"]
if not m:
    frappe.throw(_("Your student record is not set up yet."))
other = args.get("member")
if not other or other == m.name or not frappe.db.exists("SIO Member", other):
    frappe.throw(_("Pick a person."))
if frappe.utils.cint(args.get("block") if args.get("block") is not None else 1):
    if not frappe.db.exists("SIO Block", {"member": m.name, "blocked": other}):
        frappe.get_doc({"doctype": "SIO Block", "member": m.name, "blocked": other}).insert(ignore_permissions=True)
    for f in frappe.get_all("SIO Friend", or_filters=[["requester", "=", m.name], ["addressee", "=", m.name]],
                            fields=["name", "requester", "addressee"]):
        if f.requester == other or f.addressee == other:
            frappe.delete_doc("SIO Friend", f.name, ignore_permissions=True)
    frappe.response["message"] = {"blocked": 1}
else:
    for b in frappe.get_all("SIO Block", filters={"member": m.name, "blocked": other}, pluck="name"):
        frappe.delete_doc("SIO Block", b, ignore_permissions=True)
    frappe.response["message"] = {"blocked": 0}
