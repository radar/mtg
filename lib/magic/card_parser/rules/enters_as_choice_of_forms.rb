# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "As ~ enters, it becomes your choice of a 3/3 creature with flying, a 2/5 creature with vigilance, or a 0/12
      # creature with defender." (Corrupted Shapeshifter, printed "*/*") The enters trigger asks for the form; until
      # it is chosen `enters_as_copy` holds off the 0/0 state-based action. Declining takes the first form.
      class EntersAsChoiceOfForms < Data.define(:forms)
        include Rule

        LINE = /\AAs (?:~|this creature) enters, it becomes your choice of (?<forms>an? \d+\/\d+ creature with \w+(?:, an? \d+\/\d+ creature with \w+)*,? or an? \d+\/\d+ creature with \w+)\.?\z/i
        FORM = /(\d+)\/(\d+) creature with (\w+)/

        def self.parse(line)
          return unless (m = LINE.match(line))

          forms = m[:forms].scan(FORM).map { |power, toughness, keyword| [power.to_i, toughness.to_i, keyword.upcase] }
          new(forms:) if forms.all? { |_, _, keyword| Magic::Cards::Keywords.const_defined?(keyword) }
        end

        def kinds = %i[creature]
        def defines_star_stats? = true
        def hook = :etb_triggers
        def class_base_name = "EntersAsFormTrigger"

        def body_source
          entries = forms.map do |power, toughness, keyword|
            "#{form_key(power, toughness, keyword)}: { power: #{power}, toughness: #{toughness}, keyword: Keywords::#{keyword} },"
          end

          <<~RUBY
            enters_as_copy

            class FormChoice < Magic::Choice
              FORMS = {
                #{entries.join("\n    ")}
              }.freeze

              def choices = FORMS.keys

              def resolve!(form:)
                raise ArgumentError, "Invalid form \#{form.inspect}" unless FORMS.key?(form)

                stats = FORMS.fetch(form)
                actor.modify_base_power(stats[:power], until_eot: false)
                actor.modify_base_toughness(stats[:toughness], until_eot: false)
                actor.grant_keyword(stats[:keyword], until_eot: false)
                actor.copy_choice_pending = false
              end

              def decline!
                resolve!(form: choices.first)
              end
            end
          RUBY
        end

        def class_source(name)
          <<~RUBY
            class #{name} < TriggeredAbility::EnterTheBattlefield
              def call
                game.choices.add(FormChoice.new(actor:))
              end
            end
          RUBY
        end

        private

        def form_key(power, toughness, keyword) = "#{keyword.downcase}_#{power}_#{toughness}"
      end
    end
  end
end
