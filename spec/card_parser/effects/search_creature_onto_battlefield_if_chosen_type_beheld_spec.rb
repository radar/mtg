# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Search your library for a creature card with mana value X or less, reveal it, put it into your hand, then shuffle. If ~'s additional cost was paid and the revealed card is the chosen type, put that card onto the battlefield instead of putting it into your hand." do
  include_context "two player game"

  let(:text) do
    "Parsed Reunion Search {X}{G}\nSorcery\n" \
      "As an additional cost to cast ~, you may choose a creature type and behold two creatures of that type.\n" \
      "Search your library for a creature card with mana value X or less, reveal it, put it into your hand, then shuffle. " \
      "If ~'s additional cost was paid and the revealed card is the chosen type, put that card onto the battlefield instead of putting it into your hand.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedReunionSearch)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let(:spell) { Card("Parsed Reunion Search", owner: p1) }
  let!(:library_elf) { Card("Llanowar Elves", owner: p1).tap { p1.library.add(_1) } }
  let!(:library_bears) { Card("Grizzly Bears", owner: p1).tap { p1.library.add(_1) } }
  let!(:library_big) { Card("Serra Angel", owner: p1).tap { p1.library.add(_1) } }

  def cast_reunion(behold_elves:)
    elves = [ResolvePermanent("Llanowar Elves", owner: p1), ResolvePermanent("Llanowar Elves", owner: p1)]
    p1.add_mana(green: 3)
    p1.cast(card: spell, value_for_x: 2) do |action|
      action.pay_mana(x: { green: 2 }, green: 1)
      action.pay_kicker(type: "Elf", cards: elves) if behold_elves
    end
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only offers creature cards with mana value X or less" do
    cast_reunion(behold_elves: false)

    expect(game.choices.first.choices).to contain_exactly(library_elf, library_bears)
  end

  it "puts the card into your hand when the additional cost was not paid" do
    cast_reunion(behold_elves: false)
    game.resolve_choice!(target: library_elf)

    expect(p1.hand.cards).to include(library_elf)
    expect(p1.creatures.count).to eq(2)
  end

  it "puts the card onto the battlefield when the additional cost was paid and it is the chosen type" do
    cast_reunion(behold_elves: true)
    game.resolve_choice!(target: library_elf)
    game.settle!

    expect(p1.creatures.count).to eq(3)
    expect(p1.hand.cards).not_to include(library_elf)
  end

  it "puts the card into your hand when the additional cost was paid but it is not the chosen type" do
    cast_reunion(behold_elves: true)
    game.resolve_choice!(target: library_bears)

    expect(p1.hand.cards).to include(library_bears)
    expect(p1.creatures.count).to eq(2)
  end
end
