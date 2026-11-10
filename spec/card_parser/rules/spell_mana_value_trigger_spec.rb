# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast a spell with mana value N or greater" do
  include_context "two player game"

  let(:text) do
    "Parsed Big Spell Watcher {1}{R}\nCreature — Goblin Shaman\n" \
      "Whenever you cast a spell with mana value 4 or greater, ~ deals 1 damage to each opponent.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBigSpellWatcher)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Big Spell Watcher")
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does not trigger for a cheaper spell" do
    p1.add_mana(green: 2)
    p1.cast(card: Card("Titanic Growth", owner: p1)) { |a| a.pay_mana(generic: { green: 1 }, green: 1); a.targeting(p1.creatures.first) }
    game.settle!

    expect(p2.life).to eq(20)
  end

  it "triggers for a spell with mana value 4 or more" do
    p1.add_mana(white: 5)
    p1.cast(card: Card("Serra Angel", owner: p1)) { |a| a.pay_mana(generic: { white: 3 }, white: 2) }
    game.settle!

    expect(p2.life).to eq(19)
  end
end
