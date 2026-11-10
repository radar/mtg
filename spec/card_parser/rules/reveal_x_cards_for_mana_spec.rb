# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::RevealXCardsForMana do
  include_context "two player game"

  let(:text) do
    "Parsed Reveal Prophet {2}{R}{G}\nCreature — Giant Shaman\n" \
      "{T}: Reveal any number of cards with {X} in their mana cost in your hand. Add {C}{C} for each card revealed this way. " \
      "Spend this mana only on costs that contain {X}.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRevealProphet)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:prophet) { ResolvePermanent("Parsed Reveal Prophet", owner: p1) }
  let(:mind_spring) { Card("Mind Spring", owner: p1).tap { p1.hand.add(_1) } }
  let(:geyser) { Card("Volcanic Geyser", owner: p1).tap { p1.hand.add(_1) } }

  def activate!
    p1.activate_ability(ability: prophet.activated_abilities.first)
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "offers only cards with {X} in their mana cost" do
    mind_spring
    geyser
    p1.hand.add(Card("Island", owner: p1))
    activate!

    expect(game.choices.first.choices).to contain_exactly(mind_spring, geyser)
  end

  it "adds {C}{C} of restricted mana for each card revealed" do
    mind_spring
    geyser
    activate!
    game.resolve_choice!(targets: [mind_spring, geyser])

    expect(p1.restricted_mana.size).to eq(4)
  end

  it "adds nothing when no cards are revealed" do
    mind_spring
    activate!
    game.resolve_choice!(targets: [])

    expect(p1.restricted_mana).to be_empty
  end
end
