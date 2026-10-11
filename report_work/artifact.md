# Internship report template contract

Reference: C:\Users\saich\Downloads\Summer Internship Report Template (3).docx
SHA256: c69ad14f611dda65ae0e4333c5eb26cffdce971c23be2f4a13bf256150a0b7e2
Reference render: template_render/template.pdf and page-1.png through page-15.png.
Evidence: template-style.json and package-inventory.json. Reference rendered in Microsoft Word because the bundled LibreOffice renderer has no available executable on Windows. PDF rasterized with bundled Poppler.

## Page and typography system

Two portrait Letter sections, 8.5 by 11 inches, all margins 1 inch, one column, header and footer distances zero. Section one uses a distinct first page without a visible number; body section restarts at 1. Retain the three university logos, their placement, section references, and footer parts. Preliminary numbering may be lower Roman to match the template contents list. No change to page size or margins.

Body: Times New Roman 12 points, justified, 1.5 line spacing. Cover title: Times New Roman 18 points bold centered in the existing anchored text box. Candidate: 14 points bold centered on cover, 12 points bold left on declaration. Front matter and chapter headings: 16 points bold centered. Captions: 12 points italic centered, 6 points before and after. Clone body and heading patterns for expanded report content; use 12 point bold left aligned subsection headings. Black replaces red instructional slot formatting when filled. Tables retain the reference width within the 6.5 inch text area; content tables use expanding rows, light gray borders, padded cells, and repeated headers. No generic header or decorative style system.

## Components and ordered flow

Cover, declaration, academic certificate, industry certificate page, acknowledgement, contents, list of tables, list of figures, abbreviations, abstract, chapter 1 Introduction, chapter 2 System Analysis and Design, chapter 3 Implementation and Evaluation, chapter 4 Conclusion, References, Appendix I. The cover/declaration/certificate retain source logos and layout. Industry certificate page is reserved for the authentic certificate. Academic signatures remain unsigned. Add source derived diagrams and technical tables in the editable chapter slots, and source excerpts in appendix.

## Slot map and stable locations

All paragraph numbers below refer to direct body paragraphs in word/document.xml before edits, indexed from zero.
- p0 w:txbxContent title nodes in Choice and Fallback: replace title and formatting hints only; keep anchors and geometry.
- p7 and p37: candidate identity replacement, preserve paragraph role.
- p30: declaration project title; p50: academic certificate project title and candidate identity. Preserve their formal wording and signature areas.
- p23 date: retain October 2026 and existing page break.
- p66: replace industry insertion instruction with Industry Certificate heading; add company and student identity, leave space for certificate. p67 break preserved.
- p70 through p82: replace instruction prose with acknowledgement. p83 break preserved.
- table 0: fill contents rows with real report headings and bookmark based page references; remove sample empty rows and optional instructions.
- tables 1 and 2: fill actual table and figure lists using page references.
- table 3: fill abbreviations, expand rows by cloning existing rows.
- p110: abstract prose; p111 through p116: remove prompt content, preserve section break embedded in p116.
- p117 through final body paragraphs and sample table 4: editable main report slots. Replace sample diagram and caption, expand by cloning source derived paragraph/table patterns. Preserve final section properties.

## Preservation and fidelity gates

Preserve every package part byte for byte except word/document.xml, word/settings.xml and word/_rels/document.xml.rels. New PNG media parts may be added for report diagrams; reference media remains untouched. No content controls, footnote content or live main document field instructions were found; the sample figure uses literal field like text in drawing text boxes and is replaced inside its editable slot. Existing footer fields remain preserved.

Record a package part inventory and compare all preserve only hashes. Preserve original relationships and add only image relationships. Set updateFields in settings. New bookmarks and PAGEREF fields provide page navigation; update their cached results through a targeted package patch after Word pagination, without saving the package through Word. Remove all instructional placeholders, sample captions, and irrelevant sample references. Check every rendered final page for clipping, overflow, table splits, and unintended blank pages. Increased body page count is expected because chapter slots are filled. The reference itself must remain unchanged.
