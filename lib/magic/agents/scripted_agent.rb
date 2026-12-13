# frozen_string_literal: true

module Magic
  module Agents
    # An `Agent` driven by a pre-scripted queue of answers, for specs that
    # want to exercise a decision seam without hand-simulating a player.
    # Each `answers` entry is consumed, in order, by whichever `choose_*` or
    # `resolve_choice` call comes next; the queue does not care which method
    # asked, so script exactly the calls the scenario under test will make.
    class ScriptedAgent < Agent
      class OutOfAnswers < StandardError; end

      # `payments:` answers ManaPayment questions, in order, from a queue of their own (so scripts written
      # before payments were asked don't need one); once it's empty, payments are `:auto`.
      def initialize(answers: [], payments: [])
        @answers = answers.dup
        @payments = payments.dup
      end

      def choose_action(game, legal_actions) = next_answer

      def choose_targets(game, targets, count: 1) = next_answer

      def choose_blockers(game, attackers) = next_answer

      def choose_mana_payment(game, cost, available) = next_answer

      def resolve_choice(game, choice) = next_answer

      # PickOne/PickMany go through #choose_targets (one scripted answer each, as before questions existed),
      # and ManaPayment takes the next `payments:` entry (`:auto` once there are none). Every other kind,
      # X included, takes the next answer as is.
      def answer(game, question)
        case question
        when Questions::ManaPayment then @payments.empty? ? :auto : @payments.shift
        when Questions::PickOne, Questions::PickMany then super
        else next_answer
        end
      end

      private

      def next_answer
        raise OutOfAnswers, "#{self.class} has no more scripted answers" if @answers.empty?

        @answers.shift
      end
    end
  end
end
