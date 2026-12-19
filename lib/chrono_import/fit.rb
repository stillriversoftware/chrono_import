# frozen_string_literal: true

module ChronoImport
  # Reads the messages in a Garmin FIT file: just enough of the format for a
  # chronograph session. Each message is [number, {field number => integer}].
  # Text, floating-point and empty fields are left out.
  #
  # A FIT file describes its own layout. Definition records list the fields of
  # the data records that follow, so fields a newer firmware adds are no trouble.
  class Fit
    MAGIC = ".FIT".b.freeze

    # Seconds from the Unix epoch to FIT's, 1989-12-31 00:00 UTC.
    EPOCH = 631_065_600

    TIMESTAMP = 253

    # Base type => [unpack directive, value meaning "empty"]. Only the integer
    # types are needed. The "z" types use zero for empty.
    INTEGERS = {
      0x00 => ["C", 0xFF], 0x02 => ["C", 0xFF], 0x0A => ["C", 0],
      0x84 => ["S", 0xFFFF], 0x8B => ["S", 0],
      0x86 => ["L", 0xFFFFFFFF], 0x8C => ["L", 0]
    }.freeze

    Field = Data.define(:number, :size, :type)
    Definition = Data.define(:message, :big_endian, :fields, :extra_bytes)

    def self.match?(bytes) = bytes.byteslice(8, 4) == MAGIC

    def initialize(bytes)
      @bytes = bytes
      @position = 0
      @definitions = {}
    end

    def messages
      header_size = read(1).unpack1("C")
      data_size = @bytes.byteslice(4, 4).unpack1("L<")
      finish = header_size + data_size
      raise ParseError, "This FIT file is incomplete" if @bytes.bytesize < finish

      @position = header_size
      found = []
      while @position < finish
        message = read_record
        found << message if message
      end
      found
    end

    private

    def read(count)
      chunk = @bytes.byteslice(@position, count)
      raise ParseError, "This FIT file is incomplete" if chunk.nil? || chunk.bytesize < count

      @position += count
      chunk
    end

    # A record is a definition, which returns nil, or data.
    def read_record
      header = read(1).unpack1("C")
      # A compressed-timestamp header holds a time offset. The chronographs
      # don't write them, so the offset is skipped.
      return read_data((header >> 5) & 0x03) if header.anybits?(0x80)
      return read_data(header & 0x0F) if header.nobits?(0x40)

      @definitions[header & 0x0F] = read_definition(developer_fields: header.anybits?(0x20))
      nil
    end

    def read_definition(developer_fields:)
      big_endian = read(2).getbyte(1) == 1
      message = read(2).unpack1(big_endian ? "S>" : "S<")
      fields = read_fields
      extra_bytes = developer_fields ? read_fields.sum(&:size) : 0

      Definition.new(message: message, big_endian: big_endian, fields: fields, extra_bytes: extra_bytes)
    end

    def read_fields
      Array.new(read(1).unpack1("C")) do
        number, size, type = read(3).unpack("CCC")
        Field.new(number: number, size: size, type: type)
      end
    end

    def read_data(local_type)
      definition = @definitions[local_type]
      raise ParseError, "This FIT file is damaged" unless definition

      values = definition.fields.each_with_object({}) do |field, found|
        value = integer(read(field.size), field.type, definition.big_endian)
        found[field.number] = value if value
      end
      read(definition.extra_bytes)
      [definition.message, values]
    end

    def integer(raw, type, big_endian)
      directive, empty = INTEGERS[type]
      return nil unless directive

      directive += (big_endian ? ">" : "<") unless directive == "C"
      value = raw.unpack1(directive)
      value unless value == empty
    end
  end
end
