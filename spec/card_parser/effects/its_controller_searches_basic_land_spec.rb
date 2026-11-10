# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Its controller may search their library for a basic land card, put it onto the battlefield tapped, then shuffle." do
  include_context "two player game"

  let(:text) do
    "Parsed Quake Search {2}{R}\nSorcery\n" \
      "Destroy target land. Its controller may search their library for a basic land card, put it onto the battlefield tapped, then shuffle.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedQuakeSearch)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:land) { ResolvePermanent("Island", owner: p2) }
  let(:card) { Card("Parsed Quake Search", owner: p1) }

  def cast_on(target)
    p1.hand.add(card)
    p1.add_mana(red: 3)
    p1.cast(card:) do |action|
      action.targeting(target)
      action.pay_mana(generic: { red: 2 }, red: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the land's controller, not the caster, fetch a basic land tapped" do
    forest = Card("Forest", owner: p2)
    p2.library.add(forest)
    cast_on(land)

    expect(p2.graveyard.cards.map(&:name)).to include("Island")
    expect(game.choices.first.actor.controller).to eq(p2)
    game.resolve_choice!(targets: [forest])
    game.settle!

    fetched = game.battlefield.controlled_by(p2).find { _1.name == "Forest" }
    expect(fetched).not_to be_nil
    expect(fetched).to be_tapped
  end

  it "does nothing extra when the controller has no basic land in their library" do
    p2.library.cards.reject!(&:basic_land?)
    cast_on(land)

    expect(game.choices).to be_empty
  end
end
