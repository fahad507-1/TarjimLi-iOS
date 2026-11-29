// SPDX-License-Identifier: AGPL-3.0-only
// GlossaryView.swift
// ترجم لي (TARJIM LI) - شاشة قاموس الأسماء والمصطلحات المخصص (القسم 9 والقسم 10 - بدون خاصية بحث كما طُلب)

import SwiftUI
import UniformTypeIdentifiers

/// شاشة إدارة قاموس الأسماء والمصطلحات المخصص (القسم 10)
/// ملاحظة: لا تحتوي على حقل بحث التزاماً بالشرط الصريح: "لا حاجة إلى خاصية البحث داخل القاموس"
struct GlossaryView: View {
    @ObservedObject var glossaryManager = GlossaryManager.shared
    @ObservedObject var translationEngine = TranslationEngine.shared

    @State private var selectedCategoryFilter: GlossaryCategory? = nil
    @State private var showAddEntrySheet: Bool = false
    @State private var entryBeingEdited: GlossaryEntry? = nil
    @State private var inputEnglishTerm: String = ""
    @State private var inputArabicOutput: String = ""
    @State private var inputCategory: GlossaryCategory = .character

    @State private var showImportPicker: Bool = false
    @State private var exportedFileURL: URL? = nil
    @State private var feedbackMessage: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. بطاقة القواعد الخمس لترجمة الأسماء والمصطلحات (القسم 9)
                namingRulesSummaryCard

                // 2. أزرار الإضافة اليدوية والتصدير والاستيراد والاكتشاف التلقائي
                actionButtonsCard

                if let msg = feedbackMessage {
                    Text(msg)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.black)
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color.yellow)
                        .cornerRadius(10)
                }

                // 3. تنبيه التعارض عند استيراد اسم موجود مسبقاً (اسأل قبل استبداله - القسم 10)
                if !glossaryManager.pendingImportConflicts.isEmpty {
                    importConflictsResolutionSection
                }

                // 4. تصفية التصنيفات (بدون حقل بحث)
                categoryFilterPills

                // 5. قائمة الأسماء والمصطلحات
                entriesListSection
            }
            .padding(16)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("قاموس الأسماء والمصطلحات")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showAddEntrySheet) {
            addOrEditEntrySheet(isEditing: false)
        }
        .sheet(item: $entryBeingEdited) { entry in
            addOrEditEntrySheet(isEditing: true, existingID: entry.id)
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleGlossaryImport(result)
        }
    }

    // MARK: - 1. ملخص قواعد ترجمة الأسماء الخمس (القسم 9)

    private var namingRulesSummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "character.book.closed.fill")
                    .foregroundColor(.yellow)
                Text("قواعد ترجمة الأسماء والمصطلحات المطبقة تلقائياً")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 5) {
                ruleRow("١. أسماء الشخصيات: تُكتب بالعربية صوتياً (مثل Arthur ← آرثر).")
                ruleRow("٢. أسماء الأماكن والشوارع والأحياء: تبقى بالإنجليزية (مثل Saint Denis).")
                ruleRow("٣. أسماء الشركات والعلامات: تُكتب بالعربية صوتياً ولا يُترجم معناها (مثل Gold Lion ← غولد ليون، وليس الأسد الذهبي).")
                ruleRow("٤. الأسماء الخيالية والأسلحة والمركبات الخاصة: تُكتب صوتياً بالعربية (مثل Excalibur ← إكسكاليبر).")
                ruleRow("٥. الأسماء الوصفية العادية: يُترجم معناها (مثل Heavy Sniper Rifle ← بندقية قنص ثقيلة).")
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.06))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow.opacity(0.25), lineWidth: 1))
    }

    private func ruleRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(.white.opacity(0.82))
    }

    // MARK: - 2. شريط الإجراءات (إضافة، تصدير، استيراد، اكتشاف تلقائي)

    private var actionButtonsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    inputEnglishTerm = ""
                    inputArabicOutput = ""
                    inputCategory = .character
                    showAddEntrySheet = true
                } label: {
                    Label("إضافة اسم يدوياً", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.yellow)
                        .cornerRadius(10)
                }

                Button {
                    exportGlossaryFile()
                } label: {
                    Label("تصدير القاموس", systemImage: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(10)
                }

                Button {
                    showImportPicker = true
                } label: {
                    Label("استيراد القاموس", systemImage: "square.and.arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(10)
                }
            }

            if let exportURL = exportedFileURL {
                ShareLink(item: exportURL) {
                    Label("مشاركة أو حفظ ملف القاموس المصدر (JSON)", systemImage: "doc.badge.arrow.up")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.green)
                }
            }

            Toggle("إضافة الاسم تلقائياً عند اكتشاف اسم جديد مناسب أثناء اللعب", isOn: $glossaryManager.autoDiscoverNewNames)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
                .tint(.yellow)
        }
        .padding(14)
        .background(Color.white.opacity(0.05))
        .cornerRadius(14)
    }

    // MARK: - 3. قسم السؤال قبل استبدال الأسماء الموجودة عند الاستيراد (شرط القسم 10)

    private var importConflictsResolutionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.yellow)
                Text("أسماء موجودة مسبقاً في القاموس — هل تريد استبدالها؟")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
            }

            ForEach(glossaryManager.pendingImportConflicts) { conflict in
                VStack(alignment: .leading, spacing: 8) {
                    Text("الاسم الإنجليزي: \(conflict.existingEntry.englishTerm)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.yellow)
                    Text("الحالي: «\(conflict.existingEntry.arabicOutput)»  ←  المستورد: «\(conflict.importedEntry.arabicOutput)»")
                        .font(.system(size: 12))
                        .foregroundColor(.white)

                    HStack(spacing: 10) {
                        Button("استبدال بالمستورد") {
                            glossaryManager.resolveImportConflict(conflict, replaceExisting: true)
                            translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.yellow)
                        .cornerRadius(8)

                        Button("الإبقاء على الحالي") {
                            glossaryManager.resolveImportConflict(conflict, replaceExisting: false)
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.14))
                        .cornerRadius(8)
                    }
                }
                .padding(10)
                .background(Color.black.opacity(0.6))
                .cornerRadius(10)
            }

            HStack(spacing: 12) {
                Button("استبدال الكل") {
                    glossaryManager.resolveAllImportConflicts(replaceAll: true)
                    translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.yellow)

                Button("تجاهل الكل") {
                    glossaryManager.resolveAllImportConflicts(replaceAll: false)
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.gray)
            }
        }
        .padding(14)
        .background(Color.orange.opacity(0.15))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow.opacity(0.45), lineWidth: 1))
    }

    // MARK: - 4. شريط تصفية الفئات

    private var categoryFilterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    selectedCategoryFilter = nil
                } label: {
                    Text("الكل (\(glossaryManager.entries.count))")
                        .font(.system(size: 12, weight: selectedCategoryFilter == nil ? .bold : .medium))
                        .foregroundColor(selectedCategoryFilter == nil ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(selectedCategoryFilter == nil ? Color.yellow : Color.white.opacity(0.08))
                        .clipShape(Capsule())
                }

                ForEach(GlossaryCategory.allCases) { category in
                    let active = (selectedCategoryFilter == category)
                    Button {
                        selectedCategoryFilter = category
                    } label: {
                        Text(category.rawValue)
                            .font(.system(size: 12, weight: active ? .bold : .medium))
                            .foregroundColor(active ? .black : .white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(active ? Color.yellow : Color.white.opacity(0.08))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    // MARK: - 5. قائمة عناصر القاموس

    private var entriesListSection: some View {
        let filtered = glossaryManager.entries.filter { entry in
            guard let cat = selectedCategoryFilter else { return true }
            return entry.category == cat
        }

        return VStack(spacing: 10) {
            ForEach(filtered) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(entry.arabicOutput)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.yellow)
                                Text("←")
                                    .foregroundColor(.gray)
                                Text(entry.englishTerm)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(.white)
                            }

                            HStack(spacing: 8) {
                                Text(entry.category.rawValue)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.75))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.1))
                                    .cornerRadius(6)

                                if entry.isAutoDiscovered {
                                    Text("مكتشف تلقائياً")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.cyan)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.cyan.opacity(0.15))
                                        .cornerRadius(5)
                                }
                            }
                        }
                        Spacer()

                        HStack(spacing: 10) {
                            Button {
                                inputEnglishTerm = entry.englishTerm
                                inputArabicOutput = entry.arabicOutput
                                inputCategory = entry.category
                                entryBeingEdited = entry
                            } label: {
                                Image(systemName: "pencil.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.white.opacity(0.85))
                            }
                            .accessibilityLabel("تعديل الاسم")

                            if entry.arabicOutput != entry.defaultArabicOutput {
                                Button {
                                    glossaryManager.restoreDefault(id: entry.id)
                                    translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                                    showNotice("تمت استعادة الصيغة الافتراضية للاسم «\(entry.englishTerm)».")
                                } label: {
                                    Image(systemName: "arrow.uturn.backward.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(.orange)
                                }
                                .accessibilityLabel("استعادة الاسم الافتراضي")
                            }

                            Button {
                                glossaryManager.deleteEntry(id: entry.id)
                                translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                                showNotice("تم حذف الاسم من القاموس.")
                            } label: {
                                Image(systemName: "trash.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.red.opacity(0.85))
                            }
                            .accessibilityLabel("حذف الاسم")
                        }
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.06))
                .cornerRadius(12)
            }
        }
    }

    // MARK: - نافذة إضافة أو تعديل اسم

    @ViewBuilder
    private func addOrEditEntrySheet(isEditing: Bool, existingID: UUID? = nil) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(isEditing ? "تعديل الاسم في القاموس" : "إضافة اسم جديد إلى القاموس")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                VStack(alignment: .leading, spacing: 6) {
                    Text("الاسم بالإنجليزية:")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                    TextField("مثال: Gold Lion أو Arthur Morgan", text: $inputEnglishTerm)
                        .disabled(isEditing)
                        .padding(12)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                }

                Picker("تصنيف الاسم", selection: $inputCategory) {
                    ForEach(GlossaryCategory.allCases) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.menu)
                .tint(.yellow)

                HStack {
                    Text(inputCategory.ruleDescriptionArabic)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                    Spacer()
                    if !inputEnglishTerm.isEmpty && inputCategory != .placeOrStreet {
                        Button("توليد كتابة صوتية تلقائية") {
                            inputArabicOutput = PhoneticArabicTransliterator.transliterate(inputEnglishTerm)
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.yellow)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("الكتابة المعتمدة بالعربية:")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                    TextField("مثال: غولد ليون", text: $inputArabicOutput)
                        .padding(12)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                }

                Button {
                    if isEditing, let id = existingID {
                        glossaryManager.updateEntry(id: id, newArabicOutput: inputArabicOutput, newCategory: inputCategory)
                        entryBeingEdited = nil
                    } else {
                        let effectiveArabic = inputArabicOutput.trimmingCharacters(in: .whitespaces).isEmpty
                            ? PhoneticArabicTransliterator.transliterate(inputEnglishTerm)
                            : inputArabicOutput
                        glossaryManager.addOrUpdateEntry(
                            englishTerm: inputEnglishTerm,
                            arabicOutput: effectiveArabic,
                            category: inputCategory,
                            isAutoDiscovered: false
                        )
                        showAddEntrySheet = false
                    }
                    translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                    showNotice("تم حفظ الاسم في القاموس بنجاح.")
                } label: {
                    Text("حفظ في القاموس")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.yellow)
                        .cornerRadius(12)
                }

                Spacer()
            }
            .padding(20)
            .background(Color.black.ignoresSafeArea())
            .environment(\.layoutDirection, .rightToLeft)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") {
                        showAddEntrySheet = false
                        entryBeingEdited = nil
                    }
                    .foregroundColor(.yellow)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func exportGlossaryFile() {
        do {
            let jsonData = try glossaryManager.exportGlossaryJSON()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("TarjimLi_Glossary.json")
            try jsonData.write(to: url, options: .atomic)
            exportedFileURL = url
            showNotice("تم تجهيز ملف القاموس للتصدير. اضغط على «مشاركة أو حفظ ملف القاموس».")
        } catch {
            showNotice("تعذر تصدير القاموس: \(error.localizedDescription)")
        }
    }

    private func handleGlossaryImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let firstURL = urls.first else { return }
        let accessed = firstURL.startAccessingSecurityScopedResource()
        defer { if accessed { firstURL.stopAccessingSecurityScopedResource() } }

        do {
            let data = try Data(contentsOf: firstURL)
            let outcome = try glossaryManager.importGlossaryJSON(data)
            translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
            if outcome.conflictCount > 0 {
                showNotice("تمت إضافة \(outcome.addedCount) اسم جديد، ويوجد \(outcome.conflictCount) اسم مكرر ينتظر موافقتك قبل استبداله.")
            } else {
                showNotice("تم استيراد \(outcome.addedCount) اسم إلى القاموس بنجاح.")
            }
        } catch {
            showNotice("فشل استيراد ملف القاموس: تأكد من أنه ملف JSON صالح.")
        }
    }

    private func showNotice(_ text: String) {
        feedbackMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            if feedbackMessage == text { feedbackMessage = nil }
        }
    }
}
