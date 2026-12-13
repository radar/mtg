# frozen_string_literal: true

require "spec_helper"

# Every Choice subclass can be asked as questions (`Choice::Asking`): `.question_gaps` reads, off the class alone,
# whether each keyword its `resolve!` needs has a question kind and somewhere to take its options (or cost) from.
# A new choice whose shape the defaults can't read fails here until it gives them what they need (a
# `<keyword>_choices`/`choices`/`modes`/`payment_cost` method) or overrides `questions`.
RSpec.describe "Choice questions coverage" do
  # Choices that can't be asked yet, with why. Remove an entry once its choice can be asked.
  let(:known_gaps) do
    {
      "Magic::Choice::MoveToBattlefield" => "abstract: each subclass lists its own `choices`",
      "Magic::Cards::BilboThiefInTheNight::CastChoice" => "the payment is the chosen spell's cost, less {1}",
      "Magic::Cards::DisruptorFlute::NameChoice" => "naming a card: no list of every card name to offer",
      "Magic::Cards::Necromentia::NameChoice" => "naming a card: no list of every card name to offer",
    }
  end

  let(:choice_classes) do
    Zeitwerk::Registry.loaders.each do |loader|
      loader.eager_load if loader.dirs.any? { |dir| File.exist?(File.join(dir, "magic", "choice", "asking.rb")) }
    end
    ObjectSpace.each_object(Class).select { |klass| klass < Magic::Choice && klass.asks_questions? && klass.name }
  end

  it "can ask every choice's resolve! keywords as questions" do
    gaps = choice_classes.reject { known_gaps.key?(_1.name) }.filter_map do |klass|
      "#{klass.name}: #{klass.question_gaps.join('; ')}" if klass.question_gaps.any?
    end

    expect(gaps).to eq([])
  end

  it "lists only choices that still have a gap" do
    fixed = known_gaps.keys.select { |name| Object.const_get(name).question_gaps.empty? }

    expect(fixed).to eq([])
  end
end
