# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Whenever another nontoken permanent you control leaves the battlefield, choose one that hasn't been chosen this
      # turn. Create a creature token with those characteristics." plus a "• 2/2 white Fox with vigilance." bullet per
      # token (Genku, Future Shaper). The header and bullets merge into one trigger. Each bullet reuses
      # `Effects::CreateToken` for its token class. The trigger queues a `TokenChoice` offering the modes not yet chosen
      # this turn (`resolve_choice!(mode: :fox)`); the permanent remembers its choices with `choose_mode_this_turn!`.
      class ChooseUnchosenToken < Data.define(:header, :tokens)
        include Rule

        HEADER = /\AWhenever another nontoken permanent you control leaves the battlefield, choose one that hasn't been chosen this turn\. Create a creature token with those characteristics\.\z/
        BULLET = /\A• (?<head>\d+\/\d+ [a-z]+(?: and [a-z]+)? [A-Z][\w-]*(?: [A-Z][\w-]*)*)(?<keywords> with [\w ,]+?)?\.\z/

        def self.parse(line)
          return new(header: true, tokens: []) if HEADER.match?(line)
          return unless (m = BULLET.match(line))

          token = Effects::CreateToken.parse("Create a #{m[:head]} creature token#{m[:keywords]}.") or return
          new(header: false, tokens: [token])
        end

        def self.merge(rules)
          raise ParseError, "token choice needs its \"Whenever another nontoken permanent ...\" line" unless rules.any?(&:header)

          tokens = rules.flat_map(&:tokens)
          raise ParseError, "token choice needs at least two • tokens" if tokens.size < 2

          [new(header: true, tokens:)]
        end

        def kinds = PERMANENT_KINDS
        def hook = :event_handlers
        def class_base_name = "NontokenPermanentLeavesTrigger"
        def handled_event = "Events::LeftTheBattlefield"

        def mode_for(token) = token.subtypes.downcase.tr(" ", "_")

        def class_source(name)
          modes = tokens.map { "#{mode_for(_1)}: #{_1.token_const}" }.join(", ")
          body = [
            *tokens.map(&:definitions),
            <<~RUBY
              class TokenChoice < Magic::Choice
                TOKENS = { #{modes} }.freeze

                def choices = TOKENS.keys.reject { |mode| actor.mode_chosen_this_turn?(mode) }

                def prompt = "Choose a creature token to create."

                def resolve!(mode:)
                  raise ArgumentError, "invalid or already-chosen mode" unless choices.include?(mode)

                  actor.choose_mode_this_turn!(mode)
                  create_token(token: TOKENS.fetch(mode))
                end

                # The mode is mandatory, so skipping the choice takes the first one still available.
                def decline! = resolve!(mode: choices.first)
              end

              def should_perform?
                event.permanent != actor && !event.permanent.token? && event.permanent.controller == controller
              end

              def call
                choice = TokenChoice.new(actor:)
                game.choices.add(choice) if choice.choices.any?
              end
            RUBY
          ]
          "class #{name} < TriggeredAbility\n#{body.join("\n").gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
