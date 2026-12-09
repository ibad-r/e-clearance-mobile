/// Department-specific cleared copy aligned with the Riphah Employee
/// Clearance Form (Riphah/HR/XX/PM/F-003) for the 14 clearance areas.
const Map<String, String> _clearedMessagesByDepartment = {
  'hds department':
      'Employee ID Card, Health Card, and Exit Interview Form verified. Cleared by HDS.',
  'finance department':
      'No pending loans, advances, expense claims, or mobile SIM dues. Cleared by Finance.',
  'fees and dues department': 'No pending university fees or dues. Cleared.',
  'computer services department':
      'IT equipment (Laptop/Desktop/USB/Wi-Fi) and Email ID clearance verified.',
  'operations department':
      'Operations items (Fuel Card, Mobile, Stamp, Car Sticker, Keys) verified. Cleared.',
  'cms representative': 'CMS account and academic records verified. Cleared.',
  'oric':
      'No pending ORIC research grants, advances, or expense claims. Cleared.',
  'store section': 'No pending store-issued items or inventory. Cleared.',
  'warden / hostel': 'Hostel accommodation and utility bills cleared.',
  'lab in-charge / office':
      'Lab equipment and office assets verified. Cleared.',
  'information services department':
      'No pending library books or information services dues. Cleared.',
  'ward in-charge / nursing division':
      'No pending Ward / Nursing Division obligations. Cleared.',
  'pharmacy': 'No pending Pharmacy dues or items. Cleared.',
  'head of department (hod)':
      'Official Documents / Records and Department Inventory handed over. Cleared by HOD.',
};

/// Returns a department-specific cleared message when the backend does not
/// supply a custom cleared note.
String employeeDepartmentClearedMessage(String departmentName) {
  final key = departmentName.trim().toLowerCase();
  return _clearedMessagesByDepartment[key] ??
      'All clearance requirements verified. Cleared.';
}
