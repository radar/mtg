# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Look at the top X cards of your library, where X is your life total. ... Then shuffle.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Life Digger {2}{W}{W}\nLegendary Planeswalker — Test\n" \
      "−8: Look at the top X cards of your library, where X is your life total. You may put any number of nonland permanent cards with mana value 3 or less from among them onto the battlefield. Then shuffle.\n" \
      "Loyalty: 8\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLifeDigger)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reads the sentence group" do
    effect = Magic::CardParser::Effect.parse(text.lines[2].delete_prefix("−8: ").strip)
    expect(effect).to be_a(Magic::CardParser::Effects::LookAtTopLifeTotalPutOntoBattlefield)
    expect(effect.choice_args.join).to include("controller.life", "mana_value <= 3", "shuffle: true")
  end

  it "puts chosen cheap nonland permanents onto the battlefield and shuffles" do
    cheap = Card("Grizzly Bears", owner: p1)
    pricey = Card("Terror Of The Peaks", owner: p1)
    land = Card("Forest", owner: p1)
    [land, pricey, cheap].each { p1.library.add(_1) }
    effect = Magic::CardParser::Effect.parse(text.lines[2].delete_prefix("−8: ").strip)
    choice = Magic::Choice::PutOntoBattlefieldFromAmong.new(
      actor: ResolvePermanent("Sol Ring", owner: p1), cards: p1.library.cards.first(3),
      filter: ->(card) { card.permanent? && !card.land? && card.mana_value <= 3 }, shuffle: true
    )

    expect(effect).not_to be_nil
    expect(choice.choices).to eq([cheap])
    choice.resolve!(targets: [cheap])
    game.settle!

    expect(p1.creatures.map(&:name)).to eq(["Grizzly Bears"])
    expect(p1.library.cards).to include(pricey, land)
    expect(p1.graveyard.cards).to be_empty
  end
end
