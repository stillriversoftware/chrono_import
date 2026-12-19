# frozen_string_literal: true

# Real fixture paths, and builders for small synthetic exports used in edge
# cases. The builders' output is never saved as a fixture.
module Exports
  FILES = File.expand_path("../fixtures/files", __dir__)
  GARMIN_CSV = File.join(FILES, "hlp/garmin_xero_sample.csv")
  LABRADAR_CSV = File.join(FILES, "hlp/labradar_series_sample.csv")
  LABRADAR_SINGLE_ZIP = File.join(FILES, "hlp/labradar_export_single.zip")
  LABRADAR_MULTI_ZIP = File.join(FILES, "hlp/labradar_export_multi.zip")
  LABRADAR_CORRUPT_ZIP = File.join(FILES, "hlp/labradar_export_corrupt.zip")

  LABRADAR_SHOT = "0001;2500.00;2450.00;2900.00;2800.00;370.00;9.72;2026-02-28;15:37;"

  def limits(**overrides)
    ChronoImport::DEFAULT_LIMITS.with(**overrides)
  end

  # Laid out like a real ShotView export.
  def garmin_csv(shot_rows, date: "February 14, 2026 at 1:56 PM", note: "")
    <<~CSV
      "Rifle session started at 13:56"
      #,SPEED (FPS),Δ AVG (FPS),KE (FT-LB),POWER FACTOR (KGR⋅FT/S),TIME,CLEAN BORE,COLD BORE,SHOT NOTES
      #{shot_rows.join("\n")}

      -,,,,,,

      AVERAGE SPEED,2490.8,,,,,,,
      SESSION NOTE,"#{note}",,,,,,,

      -,,,,,,

      #{%(DATE, "#{date}",,,,,) if date}
      All shots included in the calculations,,,,,,,
    CSV
  end

  # A minimal LabRadar LX series file. Defaults mirror a real export: zeroed
  # conditions and an empty Notes field.
  def labradar_csv(shot_rows, series: "007", notes: "", wind_speed: "0", wind_dir: "0",
    temperature: "0", humidity: "0", pressure: "0",
    header: "Shot ID;V0;V20.33;Ke0;Ke20.33;PF20.33;Proj. Weight;Date;Time")
    <<~CSV
      sep=;
      Device ID;LBR0001;;

      Series No;#{series};;
      Total number of shots;#{format("%04d", shot_rows.length)};;

      Projectile Weight;0;gram (g);

      Notes;#{notes};
      Wind Speed;#{wind_speed};mph;
      Wind Dir.;#{wind_dir};deg;
      Temperature;#{temperature};degF;
      Humidity;#{humidity};%;
      Station Pressure;#{pressure};mbar;

      Stats - Average;2553.00;fps;

      #{header}
      #{shot_rows.join("\n")}
    CSV
  end

  # A small spreadsheet. sheets is {name => rows}, and nil cells are left out of
  # the file, as the real exports do.
  def xlsx_with(sheets)
    columns = ("A".."Z").to_a
    parts = {
      "xl/workbook.xml" => "<workbook><sheets>" + sheets.keys.map.with_index(1) { |name, n|
        %(<sheet name="#{name}" sheetId="#{n}" r:id="rId#{n}"/>)
      }.join + "</sheets></workbook>",
      "xl/_rels/workbook.xml.rels" => "<Relationships>" + sheets.keys.map.with_index(1) { |_name, n|
        %(<Relationship Id="rId#{n}" Target="worksheets/sheet#{n}.xml"/>)
      }.join + "</Relationships>"
    }
    sheets.each_value.with_index(1) do |rows, n|
      parts["xl/worksheets/sheet#{n}.xml"] = "<worksheet><sheetData>" + rows.map.with_index(1) { |row, r|
        cells = row.map.with_index { |value, c| %(<c r="#{columns[c]}#{r}" t="inlineStr"><is><t>#{value}</t></is></c>) if value }
        %(<row r="#{r}">#{cells.join}</row>)
      }.join + "</sheetData></worksheet>"
    end
    zip_with(parts)
  end

  def zip_with(files)
    Zip::OutputStream.write_buffer do |zip|
      files.each do |name, content|
        zip.put_next_entry(name)
        zip.write(content)
      end
    end.string
  end
end
