// Explicit scenario aliases. Unknown scenarios fall back to ServiceKey 4.
// Mapping across years and the Nursing program assignment require client confirmation.
#table(type table [ScenarioName = text, ServiceKey = Int64.Type], {
    {"Morgan Therin - Alzheimer's Disease: Safe Medication Administration", 1},
    {"Eloise Jennings - Type II Diabetes: Safe Medication Administration", 1},
    {"Meredith Williams - Coronary Artery Disease: Assessment", 1},
    {"Mota Perez-Medina - Room of Errors", 1},
    {"Hospital Room Orientation", 1},
    {"Stacey Jones - Post-op Pain Management", 1},
    {"Stacey Jones - Postoperative Pain Management", 1},
    {"Stacey Jones - Postoperative Pain Management Fundamentals", 1},
    {"Skills Orientation", 1},
    {"Medication Administration Orientation", 1},
    {"Angela Harrison - Depression", 2},
    {"Brandon Daniels - Anxiety", 2},
    {"Angel Velazquez - Mental Status Exam", 2},
    {"Marie Jackson - Angina", 2},
    {"Hana Kamiya-Johnson - Preterm Labor", 2},
    {"Laura Lewis - Management of the First Stage of Labor", 2},
    {"Geraldine Larson - Anemia: Blood Transfusion", 2},
    {"Obstetrics Hospital Room Orientation", 2},
    {"Blood Administration Orientation", 2}
})
