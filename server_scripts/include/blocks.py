# --- blocks (shared): people a member has blocked, or who blocked them ---
def blocked_ids(member):
    # both ways: if either has blocked the other, they don't see each other's posts, photos, requests or nudges
    if not member:
        return []
    rows = frappe.db.sql(
        """select if(member = %s, blocked, member) from `tabSIO Block` where member = %s or blocked = %s""",
        (member, member, member))
    return [r[0] for r in rows]
# --- end blocks ---
