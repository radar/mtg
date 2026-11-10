# frozen_string_literal: true

require "spec_helper"

RSpec.describe "If it's a green card, add one mana of any color." do
  include_context "two player game"

  let(:text) do
    "Parsed Recall Ramp {1}{U}\nSorcery\n" \
      "Return target instant or sorcery card from your graveyard to your hand. If it's a green card, add one mana of any color.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRecallRamp)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Recall Ramp", owner: p1) }

  def cast_on(target)
    p1.graveyard.add(target)
    p1.hand.add(card)
    p1.add_mana(blue: 2)
    p1.cast(card:) do |action|
      action.targeting(target)
      action.pay_mana(generic: { blue: 1 }, blue: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds a mana of the chosen color when the returned card is green" do
    cast_on(Card("Titanic Growth", owner: p1))

    expect(p1.hand.cards.map(&:name)).to include("Titanic Growth")
    game.resolve_choice!(color: :red)
    expect(p1.mana_pool[:red]).to eq(1)
  end

  it "adds no mana when the returned card is not green" do
    cast_on(Card("Lightning Bolt", owner: p1))

    expect(p1.hand.cards.map(&:name)).to include("Lightning Bolt")
    expect(game.choices).to be_empty
    expect(p1.mana_pool[:red]).to eq(0)
  end
end
