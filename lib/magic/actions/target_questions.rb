# frozen_string_literal: true

module Magic
  module Actions
    # The target questions (`Magic::Question`s) shared by `Cast`, `ActivateAbility` and `ActivateLoyaltyAbility`,
    # built from the thing that targets (`target_source`: the card or the ability) so each action doesn't work out
    # its target slots its own way. Gap 1 of docs/engine_gaps_plan.md.
    #
    # Shapes, in the order they are checked:
    #   - `multi_target?`: one question per entry in `target_choices` (a "slot"), ids `[:target, slot]`. A slot is
    #     optional ("up to one target creature token") when its pool includes `nil` (Gollum's Meager Meal) or the
    #     source answers `optional_target_slot?(slot)`; an optional slot is a `PickMany` of 0 to 1, a required one a
    #     `PickOne`. With `distinct_targets?`, a slot's options leave out what earlier slots chose. Once every slot
    #     is answered, the action's `targeting` is called once with them all, so its checks (`distinct_targets?`,
    #     `targets_legal?`) see them together; if it rejects them, every slot is asked again from the first.
    #   - `number_of_targets(x)` ("X target creatures", Thrive): one `PickMany` of exactly that many, id `:targets`.
    #     X is read from the action (`value_for_x`), so it has to be known first.
    #   - `divided_amount` ("3 damage divided as you choose among one, two, or three targets", Mogg Mob): a
    #     `PickMany` of 1 to `max_divided_targets` (id `:targets`), then a `Distribute` (id `:distribution`) unless
    #     the division is forced (one target, or as many targets as the amount).
    #   - anything else with `target_choices`: one `PickOne`, id `:target`.
    #
    # Options are only the legal targets (`legal_target_option?`: in the pool and not hexproof/shroud/protected
    # against the source). The including action defines `target_source`, `target_pools`,
    # `legal_target_option?(target, slot)`, `targets_x`, `apply_targets(targets, distribution)` and
    # `invalid_target_error` (the error class its `targeting` raises, listed in its `answer_errors`).
    module TargetQuestions
      # An optional slot left empty whose pool doesn't hold nil: dropped from the end of the targets.
      NO_TARGET = :__no_target__

      private

      def target_questions
        source = target_source
        return [] unless source.respond_to?(:target_choices)

        if source.respond_to?(:multi_target?) && source.multi_target?
          target_slot_questions
        elsif source.respond_to?(:number_of_targets)
          counted_target_questions
        elsif source.respond_to?(:divided_amount)
          divided_target_questions
        else
          single_target_questions
        end
      end

      # Applies an answer to one of the questions above; false when the question isn't a target question.
      def apply_target_answer(question, answer)
        case question.id
        in :target then apply_targets([answer], nil)
        in [:target, Integer => slot] then answer_target_slot(slot, answer)
        in :targets then answer_target_list(answer)
        in :distribution then answer_distribution(answer)
        else return false
        end
        true
      end

      def target_name = target_source.respond_to?(:name) ? target_source.name : target_source.class.name

      def distinct_targets_source? = target_source.respond_to?(:distinct_targets?) && target_source.distinct_targets?

      def target_options(pool, slot)
        Array(pool).compact.select { |target| legal_target_option?(target, slot) }
      end

      def single_target_questions
        options = target_options(target_pools, nil)
        return [] if options.empty?

        [Questions::PickOne.new(id: :target, prompt: "Choose a target for #{target_name}", options:)]
      end

      def target_slot_questions
        chosen = []
        Array(target_pools).each_with_index.map do |pool, slot|
          options = target_options(pool, slot)
          options -= chosen if distinct_targets_source?
          chosen << target_slot_answers[slot] if target_slot_answers.key?(slot)
          prompt = "Choose target #{slot + 1} for #{target_name}"
          if optional_target_slot?(pool, slot)
            Questions::PickMany.new(id: [:target, slot], prompt: "#{prompt} (optional)", options:, min: 0, max: 1)
          else
            Questions::PickOne.new(id: [:target, slot], prompt:, options:)
          end
        end
      end

      def optional_target_slot?(pool, slot)
        Array(pool).include?(nil) ||
          (target_source.respond_to?(:optional_target_slot?) && target_source.optional_target_slot?(slot))
      end

      def target_slot_answers
        @target_slot_answers ||= {}
      end

      # An optional slot is answered with a list of zero or one targets; a required one with the target.
      def answer_target_slot(slot, answer)
        target_slot_answers[slot] = answer.is_a?(Array) ? (answer.first || NO_TARGET) : answer
        pools = Array(target_pools)
        return unless pools.each_index.all? { |index| target_slot_answers.key?(index) }

        begin
          apply_targets(slot_targets(pools), nil)
        rescue invalid_target_error
          # Whole-set rules (`targets_legal?`, distinct targets) only fail once every slot is in: start again.
          target_slot_answers.clear
          answered_question_ids.reject! { |id| id.is_a?(Array) && id.first == :target }
          raise
        end
      end

      # Empty optional slots become nil when their pool holds nil (the card reads `targets[i]` as "none"); otherwise
      # they can only be dropped from the end, since the targets are positional.
      def slot_targets(pools)
        targets = pools.each_index.map do |index|
          target = target_slot_answers[index]
          target == NO_TARGET && Array(pools[index]).include?(nil) ? nil : target
        end
        targets.pop while targets.last == NO_TARGET
        if targets.include?(NO_TARGET)
          raise invalid_target_error, "#{target_name} can only leave its last targets empty"
        end

        targets
      end

      def counted_target_questions
        count = target_source.number_of_targets(targets_x)
        [Questions::PickMany.new(id: :targets, prompt: "Choose #{count} targets for #{target_name}",
          options: target_options(target_pools, nil), min: count, max: count, distinct: distinct_targets_source?)]
      end

      def divided_target_questions
        amount = target_source.divided_amount
        targets = [Questions::PickMany.new(id: :targets, prompt: "Choose targets to divide #{amount} among for #{target_name}",
          options: target_options(target_pools, nil), min: 1, max: target_source.max_divided_targets)]
        return targets if @divided_targets.nil? || forced_distribution(@divided_targets)

        [*targets, Questions::Distribute.new(id: :distribution, prompt: "Divide #{amount} among the targets of #{target_name}",
          options: @divided_targets, total: amount)]
      end

      def answer_target_list(targets)
        return apply_targets(targets, nil) unless target_source.respond_to?(:divided_amount) && !target_source.respond_to?(:number_of_targets)

        forced = forced_distribution(targets)
        apply_targets(targets, forced) if forced
        @divided_targets = targets
      end

      # One target takes the whole amount; as many targets as the amount take one each.
      def forced_distribution(targets)
        amount = target_source.divided_amount
        return { targets.first => amount } if targets.size == 1
        return targets.to_h { [_1, 1] } if targets.size == amount

        nil
      end

      def answer_distribution(distribution)
        missing = @divided_targets.reject { |target| distribution.key?(target) }
        if missing.any?
          raise DividedTargeting::InvalidDistribution, "every target of #{target_name} needs at least 1, missing #{missing.map { _1.respond_to?(:name) ? _1.name : _1 }.join(', ')}"
        end

        apply_targets(@divided_targets, distribution)
      end
    end
  end
end
