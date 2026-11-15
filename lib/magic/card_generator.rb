# frozen_string_literal: true

module Magic
  # Renders a CardParser::Result as Ruby source for lib/magic/cards/.
  class CardGenerator
    # A hyphen separates words ("First-Year" -> first_year / FirstYear), as in the
    # hand-written cards and the specs' Card() helper.
    def self.snake_name(name)
      name.downcase.tr("-", " ").gsub(/[^a-z0-9\s]/, "").split.join("_")
    end

    def self.const_name(name)
      name.tr("-", " ").gsub(/[^A-Za-z0-9\s]/, "").split.map { _1[0].upcase + _1[1..] }.join
    end

    def self.generate(result)
      new(result).generate
    end

    def initialize(result)
      @result = result
    end

    BUILDERS = {
      creature: "Creature", instant: "Instant", sorcery: "Sorcery", enchantment: "Enchantment",
      artifact: "Artifact", equipment: "Equipment", aura: "Aura", saga: "Saga", vehicle: "Vehicle"
    }.freeze

    def generate
      return double_faced_source if @result.back_face

      case kind
      when :basic_land then basic_land_source
      when :land then land_source
      when :planeswalker then planeswalker_source
      when :class then wrap(class_enchantment_body)
      else builder_source
      end
    end

    private

    # What sort of card this is, or UnsupportedCard for type lines not handled yet.
    def kind
      types = @result.types - ["Kindred"]
      subtypes = @result.subtypes
      return :creature if types.include?("Creature")
      raise CardParser::UnsupportedCard, "unsupported type line: #{types.join(' ')}" if types.size != 1

      case types.first
      when "Land" then land_kind
      when "Planeswalker" then :planeswalker
      when "Enchantment" then { ["Aura"] => :aura, ["Saga"] => :saga, ["Class"] => :class }.fetch(subtypes) { plain(:enchantment) }
      when "Artifact" then artifact_kind(subtypes)
      when "Instant" then plain(:instant)
      when "Sorcery" then plain(:sorcery)
      else raise CardParser::UnsupportedCard, "unsupported type: #{types.first}"
      end
    end

    def artifact_kind(subtypes)
      return :equipment if subtypes == ["Equipment"]
      return :vehicle if subtypes == ["Vehicle"]
      # "Artifact — Book" (Mazemind Tome): `type T::Artifact, "Book"` (see type_lines).
      return :artifact if subtypes.any? && !kindred? && !@result.legendary?

      plain(:artifact)
    end

    def kindred? = @result.types.include?("Kindred")

    # Card types with no subtypes to worry about (a Kindred card's are creature types).
    def plain(kind)
      raise CardParser::UnsupportedCard, "subtypes not supported for #{kind}: #{@result.subtypes.join(' ')}" if @result.subtypes.any? && !kindred?

      kind
    end

    def land_kind
      raise CardParser::UnsupportedCard, "legendary lands not supported" if @result.legendary?
      return :land if @result.supertypes.empty? && (@result.subtypes.empty? || @result.subtypes == [Types::Lands::Gate])
      return :basic_land if @result.supertypes == ["Basic"] && @result.subtypes.size == 1

      raise CardParser::UnsupportedCard, "unsupported land: #{@result.supertypes.join(' ')} #{@result.subtypes.join(' ')}"
    end

    def const
      @const ||= self.class.const_name(@result.name)
    end

    def wrap(source)
      "module Magic\n  module Cards\n#{source.gsub(/^(?=.)/, '    ')}  end\nend\n"
    end

    # A double-faced card: the back face's class first (it has no cost and takes its colours from a
    # colour indicator), then the front face, which names it with `back_face`. Both live in the
    # front face's file.
    def double_faced_source
      back = self.class.new(@result.back_face)
      return wrap([back.land_back_face_source, body_source].join("\n")) if back.send(:kind) == :land && kind != :land

      unless %i[creature planeswalker].include?(kind)
        raise CardParser::UnsupportedCard, "only creature and planeswalker double-faced cards are supported"
      end

      raise CardParser::UnsupportedCard, "the back face must be a #{kind}" unless back.send(:kind) == kind

      wrap([back.body_source, body_source].join("\n"))
    end

    # Instant("Name") do ... end plus an optional class reopening for nested classes.
    def builder_source
      wrap(builder_body(single_face: true))
    end

    # Planeswalkers are written as a Planeswalker subclass, not a DSL block:
    # card_name / planeswalker / cost / loyalty, then the loyalty ability classes.
    def planeswalker_source
      wrap(planeswalker_body)
    end

    protected

    # The land back face of a spell // land card: a plain `Card` typed Land (see RazorgrassField).
    def land_back_face_source
      check_rule_kinds(:land)
      <<~RUBY
        #{const} = Card(#{@result.name.inspect}) do
          type "Land"
        end

        class #{const} < Card
        #{indent(class_sections.join("\n\n"))}
        end
      RUBY
    end

    # This face's class(es), unwrapped.
    def body_source = kind == :planeswalker ? planeswalker_body : builder_body

    # +single_face+: a card with one face, so a missing mana cost is printed as such (Ancestral Vision, `no_mana_cost`)
    # rather than being a back face's.
    def builder_body(single_face: false)
      kind = self.kind
      require_rule(kind)
      check_rule_kinds(kind)
      lines = []
      lines << "cost #{cost_args}" if @result.mana_cost.any?
      lines << "no_mana_cost" if single_face && @result.mana_cost.empty?
      lines.concat(type_lines(kind))
      lines << "color_indicator #{@result.color_indicator.map(&:inspect).join(', ')}" if @result.color_indicator
      lines << "back_face #{self.class.const_name(@result.back_face.name)}" if @result.back_face
      lines.concat(@result.rules.flat_map(&:dsl_lines))
      if %i[creature vehicle].include?(kind)
        lines << "power #{@result.power}"
        lines << "toughness #{@result.toughness}"
      end
      base = BUILDERS.fetch(kind)
      source = +"#{const} = #{base}(#{@result.name.inspect}) do\n"
      lines.each { |l| source << "  #{l}\n" }
      source << "end\n"
      sections = class_sections
      source << "\nclass #{const} < #{base}\n#{sections.map { indent(_1) }.join("\n\n")}\nend\n" if sections.any?
      source
    end

    def planeswalker_body
      require_rule(:planeswalker)
      check_rule_kinds(:planeswalker)
      raise CardParser::UnsupportedCard, "non-legendary planeswalkers not supported" unless @result.legendary?
      raise CardParser::UnsupportedCard, "planeswalker needs a subtype" if @result.subtypes.empty?

      header = ["card_name #{@result.name.inspect}", "planeswalker #{@result.subtypes.join(' ').inspect}"]
      header << "cost #{cost_args}" if @result.mana_cost.any?
      header << "color_indicator #{@result.color_indicator.map(&:inspect).join(', ')}" if @result.color_indicator
      header << "back_face #{self.class.const_name(@result.back_face.name)}" if @result.back_face
      header << "loyalty #{@result.loyalty}"
      body = [header.join("\n"), *class_sections].join("\n\n")
      "class #{const} < Planeswalker\n#{indent(body)}\nend\n"
    end

    # A Class is a ClassEnchantment subclass like the hand-written ones (StormchasersTalent): card_name / cost,
    # Rules::ClassLevel's `level_costs`, the ability classes, then `level_abilities` naming the classes printed
    # under each "Level N" line, which Permanent leaves out until the Class reaches that level.
    def class_enchantment_body
      require_rule(:class)
      check_rule_kinds(:class)
      raise CardParser::UnsupportedCard, "legendary Class not supported" if @result.legendary?

      leveled = @result.rules.select { @result.level_of(_1) > 1 }
      # Only hooked ability classes can be gated; a rule that generates nothing (LookAtTopCard) needs no gate.
      unsupported = leveled.find { _1.body_source || _1.replacement_source }
      raise CardParser::UnsupportedCard, "#{unsupported.class.name.split('::').last} can't be gated by a Class level" if unsupported
      raise CardParser::UnsupportedCard, "DSL lines not supported on a Class" if @result.rules.any? { _1.dsl_lines.any? }

      header = ["card_name #{@result.name.inspect}"]
      header << "cost #{cost_args}" if @result.mana_cost.any?
      header << @result.rules.grep(CardParser::Rules::ClassLevel).first.level_costs_line
      @class_names = Hash.new { |hash, key| hash[key] = [] }
      body = [header.join("\n"), *class_sections]
      body << "level_abilities #{@class_names.sort.map { |level, names| "#{level} => [#{names.join(', ')}]" }.join(', ')}" if @class_names.any?
      "class #{const} < ClassEnchantment\n#{indent(body.join("\n\n"))}\nend\n"
    end

    private

    def land_source
      sections = class_sections
      header = ["NAME = #{@result.name.inspect}"]
      header << "type T::Land, T::Lands::Gate" if @result.subtypes == [Types::Lands::Gate]
      body = [header.join("\n"), *sections].join("\n\n")
      wrap("class #{const} < Land\n#{indent(body)}\nend\n")
    end

    def basic_land_source
      subtype = @result.subtypes.first
      wrap("class #{const} < BasicLand\n  type Types::Lands::#{subtype}\nend\n")
    end

    def type_lines(kind)
      return kindred_type_lines(kind) if kindred?

      case kind
      when :creature then creature_type_lines
      when :artifact
        if @result.legendary? then ["legendary_artifact"]
        elsif @result.subtypes.any? then ["type #{['T::Artifact', *@result.subtypes.map(&:inspect)].join(', ')}"]
        else []
        end
      else
        raise CardParser::UnsupportedCard, "legendary #{kind} not supported" if @result.legendary?

        []
      end
    end

    # "Kindred Artifact — Shapeshifter" -> type T::Kindred, T::Artifact, T::Creatures["Shapeshifter"]
    def kindred_type_lines(kind)
      raise CardParser::UnsupportedCard, "unsupported Kindred card: #{kind}" unless %i[artifact enchantment instant sorcery].include?(kind)
      raise CardParser::UnsupportedCard, "legendary Kindred cards not supported" if @result.legendary?
      unless (@result.subtypes - Types::Creatures.values).empty?
        raise CardParser::UnsupportedCard, "Kindred subtypes must be creature types: #{@result.subtypes.join(' ')}"
      end

      creature_types = @result.subtypes.map { "T::Creatures[#{_1.inspect}]" }
      ["type #{['T::Kindred', "T::#{kind.to_s.capitalize}", *creature_types].join(', ')}"]
    end

    def creature_type_lines
      # "Legendary Artifact Creature — Dragon" (Ramos, Dragon Engine): no DSL shortcut, so a plain `type` line.
      extras = @result.types - ["Creature"]
      if @result.legendary? && [["Artifact"], ["Enchantment"]].include?(extras)
        creature_types = @result.subtypes.map { "T::Creatures[#{_1.inspect}]" }
        return ["type #{['T::Super::Legendary', "T::#{extras.first}", 'T::Creature', *creature_types].join(', ')}"]
      end

      method = creature_type_method or raise CardParser::UnsupportedCard, "unsupported creature type line"
      @result.subtypes.empty? ? [] : ["#{method}(#{@result.subtypes.join(' ').inspect})"]
    end

    def creature_type_method
      extras = @result.types - ["Creature"]
      return "legendary_creature_type" if @result.legendary? && extras.empty?
      return if @result.legendary?

      case extras
      when [] then "creature_type"
      when ["Artifact"] then "artifact_creature_type"
      when ["Enchantment"] then "enchantment_creature_type"
      end
    end

    # A rule that only makes sense on some kinds (spell effects on instants/sorceries).
    def check_rule_kinds(kind)
      @result.rules.each do |rule|
        # A Class is an enchantment: rules for enchantments apply to it too.
        next if rule.kinds.nil? || rule.kinds.include?(kind) || (kind == :class && rule.kinds.include?(:enchantment))

        raise CardParser::UnsupportedCard, "#{rule.class.name.split('::').last} not supported on #{kind}"
      end
    end

    # Kinds whose Oracle text always includes a particular line.
    REQUIRED_RULE = {
      equipment: %w[Equip], aura: %w[Enchant], instant: %w[SpellEffect Modal], sorcery: %w[SpellEffect Modal], saga: %w[Chapter], class: %w[ClassLevel], planeswalker: %w[LoyaltyAbility]
    }.freeze

    def require_rule(kind)
      names = REQUIRED_RULE[kind] or return
      return if @result.rules.any? { names.include?(_1.class.name.split("::").last) }

      raise CardParser::ParseError, "#{kind} needs an #{names.join(' or ')} line"
    end

    # Sections for the class body: rule-provided bodies, then nested classes per hook.
    def class_sections
      bodies = @result.rules.filter_map(&:body_source).map(&:chomp)
      bodies << replacement_effects_definition if @result.rules.any?(&:replacement_source)
      hooked = @result.rules.select(&:hook)
      hooks = CardParser::Rule::HOOKS.filter_map { |hook| hook_section(hook, hooked.select { _1.hook == hook }) }
      bodies + hooks.map(&:chomp)
    end

    # One `def replacement_effects` for every rule with a `replacement_source` (Doubling Season's token and counter
    # doublers): each source is Ruby for a hash or a list of [effect class, replacement] pairs, splatted together.
    def replacement_effects_definition
      sources = @result.rules.filter_map(&:replacement_source)
      return "def replacement_effects = #{sources.first}" if sources.one?

      "def replacement_effects = [#{sources.map { "*#{_1}" }.join(', ')}]"
    end

    # The nested classes for one hook plus the `def hook = [...]` line.
    def hook_section(hook, rules)
      return if rules.empty?

      seen = Hash.new(0)
      totals = rules.reject(&:class_reference).map(&:class_base_name).tally
      named = rules.map do |rule|
        next [rule, rule.class_reference] if rule.class_reference

        base = rule.class_base_name
        [rule, totals[base] > 1 ? "#{base}#{seen[base] += 1}" : base]
      end
      # A Class's abilities from a "Level N" section, for `level_abilities` (see class_enchantment_body).
      named.each { |rule, name| @class_names[@result.level_of(rule)].concat(rule.hook_names(name)) if @result.level_of(rule) > 1 }
      classes = named.filter_map { |rule, name| rule.class_source(name) unless rule.class_reference }
      (classes + [hook_definition(hook, named)]).join("\n")
    end

    # Abilities and lifecycle triggers are lists; event handlers map event =>
    # ability, or => [abilities] when several handle one event.
    def hook_definition(hook, named)
      # Graveyard abilities are instances on the card (Card#graveyard_abilities), not classes.
      return "def #{hook} = [#{named.map { "#{_1.last}.new(source: self)" }.join(', ')}]\n" if hook == :graveyard_abilities
      # A Vehicle's own list holds its Crew ability (a Class's its LevelUp); extra abilities are added to it, not put in its place.
      return "def #{hook} = super + [#{named.map(&:last).join(', ')}]\n" if hook == :activated_abilities && %i[vehicle class].include?(kind)
      return "def #{hook} = [#{named.flat_map { |rule, name| rule.hook_names(name) }.join(', ')}]\n" unless hook == :event_handlers

      pairs = named.flat_map { |rule, name| rule.handled_events.map { [_1, name] } }.group_by(&:first).map do |event, handlers|
        names = handlers.map(&:last)
        "#{event} => #{names.size == 1 ? names.first : "[#{names.join(', ')}]"}"
      end
      # `super` holds the handlers keywords add (prowess's SpellCast trigger, ward's); merge so they aren't lost.
      "def event_handlers = super.merge({ #{pairs.join(', ')} }) { |_, old, new| [*old, *new] }\n"
    end

    def indent(source)
      source.lines.map { |line| line.strip.empty? ? line : "  #{line}" }.join.chomp
    end

    def cost_args
      @result.mana_cost.map { |k, v| "#{k}: #{v}" }.join(", ")
    end
  end
end
