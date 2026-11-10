# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::RevealFromOpeningHandLookTopFour do
  include_context "two player game"

  let(:text) do
    "Parsed Opening Devourer {5}{C}{C}\nCreature — Eldrazi\n" \
      "You may reveal ~ from your opening hand. If you do, at the beginning of your first upkeep, look at the top four cards " \
      "of your library. You may put one of those cards back on top of your library. Exile the rest.\n6/6\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedOpeningDevourer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Opening Devourer", owner: p1) }

  before do
    p1.hand.add(card)
    game.add_choice(Magic::Choice::RevealFromOpeningHand.new(card: card))
  end

  def stock_library
    %w[Forest Island Swamp Mountain Plains].each { |name| p1.library.add(Card(name, owner: p1)) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "waits for the owner's first upkeep, then exiles all but one of the top four" do
    stock_library
    game.resolve_choice!

    expect(game.choices).to be_empty
    go_to_main_phase!
    game.settle!

    choice = game.choices.first
    expect(choice).to be_a(Magic::Cards::ParsedOpeningDevourer::TopFourChoice)
    kept = choice.looked_at.first
    game.resolve_choice!(target: kept)

    expect(game.exile.cards.size).to eq(3)
    expect(game.exile.cards).not_to include(kept)
  end

  it "does nothing when the reveal is declined" do
    stock_library
    game.skip_choice!
    game.next_turn
    game.next_turn
    game.settle!

    expect(game.exile.cards).to be_empty
  end
end
