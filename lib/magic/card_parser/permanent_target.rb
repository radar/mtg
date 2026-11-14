# frozen_string_literal: true

module Magic
  class CardParser
    # "target creature", "target artifact an opponent controls", "another target
    # creature you control", "target attacking Goblin you control", ... -> the Ruby
    # expression for the permanents that phrase can target ("another" leaves out
    # Effect::THIS). A capitalised creature type ("target Elf you control") is a creature
    # of that type.
    module PermanentTarget
      KINDS = { "creature" => "creatures", "artifact" => "artifacts", "enchantment" => "enchantments", "land" => "lands", "planeswalker" => "planeswalkers",
                "nonland permanent" => "nonland", "permanent" => "permanents" }.freeze
      CONTROLLERS = {
        nil => "battlefield",
        "you control" => "battlefield.controlled_by(controller)",
        "you own" => "battlefield.owned_by(controller)",
        "an opponent controls" => "battlefield.not_controlled_by(controller)",
        "you don't control" => "battlefield.not_controlled_by(controller)",
        "defending player controls" => "battlefield.not_controlled_by(controller)"
      }.freeze
      # "artifact or creature" etc.: a target that may be any of several kinds.
      UNIONS = { "artifact or enchantment" => %w[artifacts enchantments], "artifact or creature" => %w[artifacts creatures],
                 "creature or enchantment" => %w[creatures enchantments], "creature or planeswalker" => %w[creatures planeswalkers],
                 "artifact or land" => %w[artifacts lands], "creature or land" => %w[creatures lands],
                 "artifact, enchantment, or land" => %w[artifacts enchantments lands],
                 "artifact, creature, or enchantment" => %w[artifacts creatures enchantments],
                 # Vivien Reid: "with flying" qualifies only the creature.
                 "artifact, enchantment, or creature with flying" => ["artifacts", "enchantments", "creatures.select { _1.has_keyword?(Keywords::FLYING) }"] }.freeze
      COLORS = %w[white blue black red green].freeze
      # "nonblack", "non-Human"-free: a color, "basic" or card type the candidates must not be.
      NEGATIONS = (COLORS + %w[basic creature artifact enchantment]).freeze
      # "with flying", "with mana value 3 or greater", "with power 4 or greater", "with mana value X or less" (X of
      # a spell, inside a modal bullet): a filter on the candidates.
      KEYWORDS = %w[flying reach defender haste trample deathtouch lifelink menace vigilance first\ strike double\ strike indestructible hexproof shroud].freeze
      WITH = /(?<qualifier>#{KEYWORDS.join('|')}|(?:mana value|power|toughness) (?:\d+|X) or (?:greater|less))/i
      # Every creature type the engine knows, longest first so "Elemental" beats "Elf".
      CREATURE_TYPES = Magic::Types::Creatures.values.sort_by { -_1.size }.join("|").freeze
      # "green", "green or white": the target must have one of these colours.
      COLOR_LIST = /(?:#{COLORS.join('|')})(?: or (?:#{COLORS.join('|')}))?/i
      PATTERN = /(?<up_to>up to one )?(?<another>another |other )?target (?<attacking>attacking (?<or_blocking>or blocking )?)?(?<tapped>tapped )?(?<modified>modified )?(?<multicolored>multicolored )?(?<legendary>legendary )?(?<artifact_creature>artifact (?=creature\b))?(?:non-?(?<negated>#{NEGATIONS.join('|')}) )?(?:(?<color>#{COLOR_LIST}) )?(?<kind>#{UNIONS.keys.join('|')}|#{KINDS.keys.join('|')}|(?-i:(?:#{CREATURE_TYPES})\b))(?: with #{WITH})?(?<colored> that's one or more colors)?(?: that's (?<that_color>#{COLOR_LIST}))?(?: (?<controller>#{CONTROLLERS.keys.compact.join('|')}))?(?: with #{WITH})?/i

      # Whether the match names creatures ("target creature", "target Elf"), not another card type.
      def self.creature?(match) = match[:kind].downcase == "creature" || creature_type?(match)

      def self.creature_type?(match) = !KINDS.key?(match[:kind].downcase) && !UNIONS.key?(match[:kind].downcase)

      # "it" / "that creature": whatever an earlier effect of the same ability targeted.
      PRONOUN = /(?<pronoun>it|that creature|that permanent)/i
      # "enchanted creature" / "equipped creature": what the Aura or Equipment is attached to.
      ATTACHED = /(?<attached>enchanted|equipped) creature/i
      # A permanent an effect acts on: a new target, an earlier target or the attached creature.
      REFERENCE = /(?:#{PATTERN}|#{PRONOUN}|#{ATTACHED})/i

      # What a REFERENCE match refers to: `choices` (Ruby for the legal targets, or nil
      # when nothing new is targeted) and `object` (Ruby for the permanent itself).
      # `optional` for "up to one target ...".
      Reference = Data.define(:choices, :object, :optional) do
        def initialize(choices:, object:, optional: false) = super

        # Refers to what an earlier effect targeted; EffectList checks there is one.
        def earlier_target? = choices.nil? && object == "target"
      end

      # A match of REFERENCE, or of PATTERN alone.
      def self.reference(match)
        group = ->(name) { match.names.include?(name) ? match[name] : nil }
        if group.("pronoun") then Reference.new(choices: nil, object: "target")
        elsif group.("attached") then Reference.new(choices: nil, object: "#{Effect::THIS}.attached_to")
        else Reference.new(choices: choices(match), object: "target", optional: optional?(match))
        end
      end

      # "up to one target ...": the target may be left unchosen.
      def self.optional?(match) = !match[:up_to].nil?

      # "with flying" / "with mana value N or greater|less" -> a `.select` over the candidates.
      def self.with_filter(with)
        if (m = /(mana value|power|toughness) (\d+|X) or (greater|less)/i.match(with))
          ".select { _1.#{m[1].downcase.tr(' ', '_')} #{m[3].downcase == 'greater' ? '>=' : '<='} #{Number.parse(m[2])} }"
        else
          ".select { _1.has_keyword?(Keywords::#{with.upcase.tr(' ', '_')}) }"
        end
      end

      # "black" / "black or red" -> a `.select` keeping permanents of (any of) those colours.
      def self.color_filter(text)
        colors = text.downcase.split(" or ")
        return ".select { _1.colors.include?(:#{colors.first}) }" if colors.one?

        ".select { (_1.colors & %i[#{colors.join(' ')}]).any? }"
      end

      def self.choices(match)
        base = CONTROLLERS.fetch(match[:controller]&.downcase)
        permanents = if UNIONS.key?(match[:kind].downcase)
                       "(#{UNIONS.fetch(match[:kind].downcase).map { "#{base}.#{_1}" }.join(' + ')})"
                     elsif creature_type?(match)
                       "#{base}.creatures.by_any_type(#{match[:kind].inspect})"
                     else
                       "#{base}.#{KINDS.fetch(match[:kind].downcase)}"
                     end
        if match[:attacking]
          permanents += match[:or_blocking] ? ".select { game.current_turn.attacking?(_1) || game.current_turn.blocking?(_1) }" : ".attacking"
        end
        [match[:color], match[:that_color]].compact.each { permanents += color_filter(_1) }
        if match[:negated]
          permanents += if COLORS.include?(match[:negated].downcase) then ".reject { _1.colors.include?(:#{match[:negated].downcase}) }"
                        elsif match[:negated].casecmp?("basic") then ".reject(&:basic_land?)"
                        else ".reject(&:#{match[:negated].downcase}?)"
                        end
        end
        permanents += ".select(&:tapped?)" if match[:tapped]
        permanents += ".select(&:modified?)" if match[:modified]
        permanents += ".select(&:multi_colored?)" if match[:multicolored]
        permanents += ".select(&:legendary?)" if match[:legendary]
        permanents += ".select(&:artifact?)" if match[:artifact_creature]
        permanents += ".reject(&:colorless?)" if match[:colored]
        permanents += with_filter(match[:qualifier]) if match[:qualifier]
        match[:another] ? "(#{permanents} - [#{Effect::THIS}])" : permanents
      end
    end
  end
end
