/// Department-specific cleared/not-required copy and official post-clearance
/// notes aligned with the Riphah University Clearance Form
/// (RIPHAH/SSD/OFD/Clearance form/2022).
const Map<String, String> _clearedByCode = {
  'LIBRARY': 'No pending library books or fines. Cleared by Library.',
  'FEE_DUES':
      'No pending university fees or dues. Cleared by Fee & Dues Department.',
  'STUDENT_SERVICE':
      'No pending holds or obligations. Cleared by Student Service Department.',
  'LABORATORY':
      'Lab equipment and requirements verified. Cleared by Laboratory.',
  'COORDINATION_OFFICE':
      'Required documents and records verified. Cleared by Coordination Office.',
};

const Map<String, String> _clearedByName = {
  'library': 'No pending library books or fines. Cleared by Library.',
  'fee & dues department':
      'No pending university fees or dues. Cleared by Fee & Dues Department.',
  'fee & dues':
      'No pending university fees or dues. Cleared by Fee & Dues Department.',
  'student service department':
      'No pending holds or obligations. Cleared by Student Service Department.',
  'student service':
      'No pending holds or obligations. Cleared by Student Service Department.',
  'laboratory':
      'Lab equipment and requirements verified. Cleared by Laboratory.',
  'laboratory (if required)':
      'Lab equipment and requirements verified. Cleared by Laboratory.',
  'coordination office':
      'Required documents and records verified. Cleared by Coordination Office.',
};

/// Official post-clearance instructions from RIPHAH/SSD/OFD/Clearance form/2022.
const List<String> studentPostClearanceNotes = [
  'For refund cases, submit original security form at F&D office.',
  'Submit a copy for transcript at SSD office.',
  'Submit a copy for record at coordination office.',
];

String studentDepartmentClearedMessage({String? code, required String name}) {
  final normalizedCode = code?.trim().toUpperCase();
  if (normalizedCode != null && _clearedByCode.containsKey(normalizedCode)) {
    return _clearedByCode[normalizedCode]!;
  }
  final normalizedName = name.trim().toLowerCase();
  return _clearedByName[normalizedName] ??
      'All clearance requirements verified. Cleared.';
}

String studentDepartmentNotRequiredMessage({
  String? code,
  required String name,
}) {
  final normalizedCode = code?.trim().toUpperCase();
  final normalizedName = name.trim().toLowerCase();
  if (normalizedCode == 'LABORATORY' ||
      normalizedName.startsWith('laboratory')) {
    return 'Not required for your program.';
  }
  return 'Not required for this clearance request.';
}
