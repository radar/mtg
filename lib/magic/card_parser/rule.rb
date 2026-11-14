# frozen_string_literal: true

module Magic
  class CardParser
    # A rules-text pattern the parser understands. Each rule lives in
    # lib/magic/card_parser/rules/ and owns both halves of the job:
    #
    #   Rule.parse(line)   -> rule instance, or nil when the line isn't this rule's
    #   #dsl_lines         -> lines for the Creature("...") DSL block
    #   #hook              -> :static_abilities / :activated_abilities / :etb_triggers / :ltb_triggers /
    #                         :death_triggers / :event_handlers when the rule
    #                         needs a nested class in the class reopening
    #   #handled_event     -> event class name, for the :event_handlers hook
    #   #body_source       -> Ruby for the class reopening's body (e.g. `enchant "Creature"`)
    #   #class_base_name   -> name for that nested class ("ManaAbility")
    #   #class_source(name)-> Ruby source of the nested class
    #   #class_reference   -> name of an existing class to list in the hook instead of a
    #                         nested class (e.g. "Abilities::Static::Changeling")
    #
    # Include this module in a `Data.define(...)` class and it is picked up
    # automatically — no registration needed.
    module Rule
      HOOKS = %i[static_abilities activated_abilities graveyard_abilities etb_triggers ltb_triggers death_triggers cast_triggers event_handlers].freeze
      # Kinds of card that become permanents, for rules only permanents can have.
      PERMANENT_KINDS = %i[creature enchantment artifact equipment aura saga class vehicle land planeswalker].freeze

      def self.all
        CardParser.load_all("rules", Rules)
      end

      def self.included(base)
        base.extend(ClassMethods)
      end

      module ClassMethods
        # Combine every instance a card produced for this rule (e.g. two keyword lines).
        def merge(rules) = rules
      end

      # Kinds of card (:instant, :creature, ...) this rule may appear on; nil means any.
      def kinds = nil
      def dsl_lines = []
      def hook = nil
      # True for a rule that sets the card's stats when a printed "*" stands in for them (Corrupted Shapeshifter's "*/*").
      def defines_star_stats? = false
      def body_source = nil
      # Ruby for this rule's share of `replacement_effects` (a hash or list of pairs); the generator combines every
      # rule's into one method, so two replacement rules on one card don't overwrite each other.
      def replacement_source = nil
      def class_base_name = nil
      def handled_event = nil
      # Events the one trigger class is listed under; a rule that answers several (cast or copy) overrides this.
      def handled_events = [handled_event]
      def class_source(_name) = nil
      # Names listed in the hook's `def`; a rule that generates several classes lists them all.
      def hook_names(name) = [name]
      def class_reference = nil
    end
  end
end
