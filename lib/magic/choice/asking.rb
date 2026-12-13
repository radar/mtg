# frozen_string_literal: true

module Magic
  class Choice
    # A pending `Choice` as a list of `Magic::Question`s, one per keyword its `resolve!` takes, so any `Agent` can
    # answer any choice without a table of choice classes (roadmap C2c; `docs/engine_gaps_plan.md`, Gap 5).
    #
    #   choice.next_question(answers)  # => [keyword, question], or nil once everything is answered
    #   choice.arguments_for(answers)  # => keyword arguments for `resolve!`, or :skip to decline it
    #
    # `answers` is a Hash of keyword => answer built up one question at a time, so a later question can depend
    # on an earlier answer (scry: the cards left on top are ordered after the ones sent to the bottom).
    #
    # Most choices need nothing of their own: `#questions` reads the keywords off `resolve!` and asks each the
    # way its name says (`KINDS`). A "you may" choice (a `Choice::May`, or a `resolve!` with no keywords) first
    # asks `ACCEPT`; answering false declines it (`game.skip_choice!`). Options come from, in order: a
    # `<keyword>_choices` method, `modes` (for `mode:`), `choices`, `candidates`, and, for colours and creature
    # types, every colour or creature type. How many to pick comes from `choice_amount`, `upto` or `amount`.
    # A choice whose shape these rules can't read overrides `questions` (and `arguments_for` if its answers
    # aren't its keyword arguments as they are). `.question_gaps` says statically what a class is missing;
    # `spec/game/choice_questions_spec.rb` holds every class to it.
    module Asking
      ACCEPT = :accept

      PICK_ONE = %i[target card permanent sacrifice choice destination type form parity counter_type keyword color
                    creature_type door pile position mode name land elf discard beheld].freeze
      PICK_MANY = %i[targets cards sacrifices choices permanents creatures colors discarded chosen face_down].freeze
      NUMBER = %i[x value_for_x amount life].freeze
      DISTRIBUTE = %i[distribution].freeze
      YES_NO = %i[untap flashback overloaded pay pay_life to_hand to_graveyard].freeze
      MANA = %i[payment].freeze

      KINDS = [PICK_ONE, PICK_MANY, NUMBER, DISTRIBUTE, YES_NO, MANA].zip(
        %i[pick_one pick_many number distribute yes_no mana]
      ).flat_map { |keywords, kind| keywords.map { [_1, kind] } }.to_h.freeze

      # The order keywords are asked in: X before anything it changes, the payment last.
      ORDER = %i[number pick_one pick_many distribute yes_no mana].freeze

      # Singular/plural pairs a `resolve!` takes either of (`card: nil, cards: nil`): only one is asked.
      PAIRS = { target: :targets, card: :cards }.freeze

      def self.included(base)
        base.extend(ClassMethods)
      end

      module ClassMethods
        # Why `.questions` can't ask what `resolve!` needs, as a list of reasons (empty when it can). Read off the
        # class alone, so a spec can check every choice without building one.
        def question_gaps
          return [] unless asks_questions?
          return [] if custom_questions?

          params = resolve_parameters
          return ["resolve! takes ** and no ancestor names its keywords"] unless params

          params.filter_map do |type, keyword|
            kind = KINDS[keyword]
            # An optional keyword with no known kind is left to its default; a payment always needs a cost.
            next if type == :key && kind != :mana
            next "no question kind for #{keyword}:" unless kind
            next "no options for #{keyword}:" if %i[pick_one pick_many distribute].include?(kind) && !option_source?(keyword)
            next "no cost for #{keyword}:" if kind == :mana && !(method_defined?(:payment_cost) || method_defined?(:mana))

            nil
          end
        end

        # Whether this class is a choice that gets made (an abstract base such as `Choice::May` has no `resolve!`).
        def asks_questions? = method_defined?(:resolve!)

        def custom_questions? = instance_method(:questions).owner != Asking

        # `resolve!`'s parameters. A `resolve!(**args)` that hands its arguments to `super` (Opt's scry, then draw)
        # takes what the nearest ancestor's `resolve!` names; nil if none does.
        def resolve_parameters
          ancestors.each do |mod|
            next unless mod.method_defined?(:resolve!, false) || mod.private_method_defined?(:resolve!, false)

            params = mod.instance_method(:resolve!).parameters
            return params unless params.any? { |type, _| type == :keyrest }
          end
          nil
        end

        def option_source?(keyword)
          method_defined?(:"#{keyword}_choices") || method_defined?(:choices) || method_defined?(:candidates) ||
            method_defined?(:target_choices) ||
            %i[color colors creature_type].include?(keyword) ||
            (keyword == :mode && instance_method(:modes).owner != Choice)
        end
      end

      # Every question this choice asks, given the answers so far, as [keyword, question] pairs.
      def questions(answers = {})
        return [[ACCEPT, accept_question]] if answers[ACCEPT] == false

        ordered = asked_keywords.each_with_index.sort_by { |(keyword, _), index| [ORDER.index(KINDS[keyword]), index] }.map(&:first)
        pairs = ordered.filter_map do |keyword, required|
          question = default_question(keyword, required, answers)
          [keyword, question] if question
        end
        asks_to_accept? ? [[ACCEPT, accept_question], *pairs] : pairs
      end

      def next_question(answers)
        return nil if answers[ACCEPT] == false

        questions(answers).find { |keyword, _| !answers.key?(keyword) }
      end

      # The keyword arguments for `resolve!` (or :skip, for `game.skip_choice!`) from a full set of answers.
      def arguments_for(answers)
        return :skip if answers[ACCEPT] == false

        answers.except(ACCEPT).each_with_object({}) do |(keyword, answer), arguments|
          if KINDS[keyword] == :mana
            payment = payment_argument(answer, answers)
            arguments[keyword] = payment unless payment.nil?
          elsif !answer.nil?
            arguments[keyword] = answer
          end
        end
      end

      # A "you may" choice (`Choice::May`, a `may?` of its own, or a `resolve!` with nothing to answer): asked
      # `ACCEPT` first, and declined with `game.skip_choice!`.
      def asks_to_accept?
        (respond_to?(:may?) && may?) || self.class.resolve_parameters&.empty?
      end

      # Choices whose `resolve!(payment: nil)` pays automatically when no payment is given (`Choice::PayMana`).
      # Everything else is given the mana itself, as `Player#pay_mana` takes it (`{ green: 2 }`).
      def auto_pays_without_payment? = false

      private

      def accept_question
        Questions::YesNo.new(id: ACCEPT, prompt: prompt || "#{self.class.name.to_s.split('::').last || 'Choice'}: accept?")
      end

      # The keywords to ask, as [keyword, required?]; of a singular/plural pair, whichever fits how many are chosen.
      def asked_keywords
        params = self.class.resolve_parameters
        raise NotImplementedError, "#{self.class}#resolve! takes ** and no ancestor names its keywords" unless params

        keywords = params.filter_map { |type, name| [name, type == :keyreq] if %i[key keyreq].include?(type) && KINDS.key?(name) }.to_h
        PAIRS.each do |single, plural|
          next unless keywords.key?(single) && keywords.key?(plural)

          drop, keep = pick_range(plural, true).max.to_i > 1 ? [single, plural] : [plural, single]
          next if keywords[drop]

          keywords.delete(drop)
          # One of the pair has to be given, unless picking none is allowed ("up to one").
          keywords[keep] = true unless respond_to?(:upto) || zero_allowed?
        end
        keywords
      end

      def default_question(keyword, required, answers)
        prompt = self.prompt
        case KINDS[keyword]
        when :pick_one then pick_one_question(keyword, required, prompt)
        when :pick_many
          range = pick_range(keyword, required)
          Questions::PickMany.new(id: keyword, prompt:, options: options_for(keyword), min: range.min, max: range.max)
        when :number then Questions::Number.new(id: keyword, prompt:, min: 0, max: number_max)
        when :distribute
          Questions::Distribute.new(id: keyword, prompt:, options: options_for(keyword), total: distribution_total)
        when :yes_no then Questions::YesNo.new(id: keyword, prompt:)
        when :mana then mana_question(keyword, answers)
        end
      end

      def pick_one_question(keyword, required, prompt)
        options = options_for(keyword)
        optional = !required || zero_allowed?
        return nil if options.empty? && !required

        options += [nil] if optional && !options.include?(nil)
        Questions::PickOne.new(id: keyword, prompt:, options:)
      end

      def zero_allowed?
        respond_to?(:choice_amount) && choice_amount.is_a?(Range) && choice_amount.min.to_i.zero?
      end

      # How many of `keyword`'s options to pick: `choice_amount`, else up to `upto`, else exactly `amount`, else
      # any number. Capped at the number of options.
      def pick_range(keyword, required)
        size = options_for(keyword).size
        listed = respond_to?(:choices) && !%i[color colors creature_type].include?(keyword) ? choices : nil
        range = if listed.is_a?(Targets::Choices) then listed.min..listed.max
                elsif respond_to?(:choice_amount) then Range.new(*Array(choice_amount.is_a?(Range) ? [choice_amount.min, choice_amount.max] : [choice_amount, choice_amount]))
                elsif respond_to?(:upto) then 0..upto
                elsif respond_to?(:amount) && amount.is_a?(Integer) then (required ? amount : 0)..amount
                else 0..size
                end
        [range.min.to_i, size].min..[range.max.to_i, size].min
      end

      def options_for(keyword)
        # `target_choices` is `Choice::Targeted`'s (and Cast's) wrapper of `choices`, not the convention.
        if !%i[target targets].include?(keyword) && respond_to?(:"#{keyword}_choices")
          return list_of(public_send(:"#{keyword}_choices"))
        end
        return modes.keys if keyword == :mode && modes.any?
        if %i[color colors creature_type].include?(keyword)
          listed = respond_to?(:choices) ? list_of(choices) : []
          return listed if listed.any?
          return keyword == :creature_type ? creature_type_options : Mana::COLORS.dup
        end
        return list_of(choices) if respond_to?(:choices)
        return list_of(candidates) if respond_to?(:candidates)
        return list_of(target_choices) if respond_to?(:target_choices)

        []
      end

      # A plain Array of whatever a choices method returns (an Array, a CardList, a `Targets::Choices`).
      def list_of(list)
        list = list.choices if list.is_a?(Targets::Choices)
        list.respond_to?(:to_a) ? list.to_a.dup : Array(list)
      end

      # Every creature type, the ones the chooser's creatures have first.
      def creature_type_options
        all = Types::Creatures.values.sort
        all.select { |type| chooser.creatures.any? { _1.type?(type) } } | all
      end

      def number_max = respond_to?(:max) ? max : nil

      def distribution_total
        %i[total divided_amount amount damage].each { |name| return public_send(name) if respond_to?(name) }
        raise NotImplementedError, "#{self.class} has no total to distribute"
      end

      def mana_question(keyword, answers)
        # The cost can depend on X ("pay {X}"): wait for it.
        return nil if asked_keywords.any? { |name, _| KINDS[name] == :number && !answers.key?(name) }

        cost = mana_cost_for(answers)
        return nil unless cost

        Questions::ManaPayment.new(id: keyword, prompt: prompt, cost: cost)
      end

      def mana_cost_for(answers)
        x = answers[:x] || answers[:value_for_x]
        if respond_to?(:payment_cost)
          method(:payment_cost).arity.zero? ? payment_cost : payment_cost(x)
        elsif respond_to?(:mana) && mana.is_a?(Hash)
          mana
        end
      end

      # A ManaPayment answer as `resolve!` takes it: an explicit Hash as given; `:auto` left out when the choice
      # pays for itself, else the mana in the chooser's pool that covers the cost.
      def payment_argument(answer, answers)
        return answer unless answer == :auto
        return nil if auto_pays_without_payment?

        cost = mana_cost_for(answers)
        cost && auto_mana_payment(cost)
      end

      # The mana (as `Player#pay_mana` takes it) the chooser's pool would spend on `cost`: each coloured symbol from
      # its own colour, generic from whatever is left, most plentiful first. nil if the pool can't cover it.
      def auto_mana_payment(cost)
        pool = chooser.mana_pool.to_h.transform_values(&:to_i)
        payment = Hash.new(0)
        cost.each do |color, count|
          next if %i[generic x].include?(color) || !count.is_a?(Integer)
          return nil if pool.fetch(color, 0) < count

          pool[color] -= count
          payment[color] += count
        end
        generic = cost[:generic].to_i
        pool.sort_by { -_2 }.each do |color, available|
          spend = [available, generic].min
          next unless spend.positive?

          payment[color] += spend
          generic -= spend
        end
        generic.positive? ? nil : payment.to_h
      end
    end
  end
end
