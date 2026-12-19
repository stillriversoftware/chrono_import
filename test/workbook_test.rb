# frozen_string_literal: true

require "test_helper"
require "chrono_import/fixtures"

class WorkbookTest < ChronoImportTest
  test "real sheets come back in workbook order, with empty cells in place" do
    sheets = workbook(File.binread(ChronoImport::Fixtures.path("garmin-xero-c1/Shotview_i.xlsx"))).sheets

    assert_equal 14, sheets.length
    assert_equal ["108 eldm 06_Apr@13-52", "105 hybrid 31.0gt 06_Apr@13-36"], sheets.first(2).map(&:name)
    assert_equal "Rifle Cartridge 06_Apr@11-07", sheets[9].name
    assert_equal ["1", "2783.0", "2.0", nil, nil, "1:57:11\u202FPM"], sheets.first.rows[2]
  end

  test "text in runs, special characters, plain numbers and blank cells" do
    xml = <<~XML
      <x:worksheet><x:sheetData><x:row r="1"><x:c r="A1" t="s"><x:v>1</x:v></x:c><x:c r="B1"/><x:c r="C1"><x:v>2519.5</x:v></x:c>
      <x:c r="D1" t="inlineStr"><x:is><x:t>a &lt; b &amp;amp; &#233;&#x394;</x:t></x:is></x:c><x:c r="ZZ1"><x:v>9</x:v></x:c></x:row></x:sheetData></x:worksheet>
    XML
    bytes = zip_with(
      "xl/workbook.xml" => '<x:workbook><x:sheets><x:sheet name="A &amp; B" r:id="rId7"/></x:sheets></x:workbook>',
      "xl/_rels/workbook.xml.rels" => '<Relationships><Relationship Target="/xl/worksheets/one.xml" Id="rId7"/></Relationships>',
      "xl/sharedStrings.xml" => "<sst><si/><si><r><t>Two </t></r><r><t>runs</t></r></si></sst>",
      "xl/worksheets/one.xml" => xml
    )
    sheet = workbook(bytes).sheets.first

    assert_equal "A & B", sheet.name
    assert_equal [["Two runs", nil, "2519.5", "a < b &amp; é\u0394"]], sheet.rows
  end

  test "a zip that isn't a spreadsheet isn't one" do
    assert_nil workbook(File.binread(LABRADAR_MULTI_ZIP))
    assert_nil workbook(File.binread(LABRADAR_CORRUPT_ZIP))
  end

  test "some other spreadsheet is unsupported" do
    assert_raises(ChronoImport::UnsupportedFormatError) { parse(xlsx_with("Budget" => [%w[Item Cost], %w[Primers 80]])) }
  end

  test "a spreadsheet with a part missing is a ParseError" do
    bytes = zip_with("xl/workbook.xml" => "<workbook><sheets></sheets></workbook>")

    assert_raises(ChronoImport::ParseError) { parse(bytes) }
  end

  test "the limits apply" do
    bytes = File.binread(ChronoImport::Fixtures.path("garmin-xero-c1/Shotview_i.xlsx"))

    [{sessions: 13}, {archive_entries: 5}, {entry_bytes: 1_000}, {expanded_bytes: 20_000}, {shots_per_session: 76}, {total_shots: 100}].each do |limit|
      assert_raises(ChronoImport::LimitExceededError, limit.inspect) { parse(bytes, limits: limits(**limit)) }
    end
  end

  private

  def workbook(bytes) = ChronoImport::Workbook.open(bytes)
end
