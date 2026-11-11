# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::SpendAnyManaType do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Menagerie Vizier {3}{G}\nCreature — Snake Cleric\nYou can spend mana of any type to cast creature spells.\n3/4\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def cast_with_blue(name, cost)
    card = Card(name, owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(blue: 2)
    p1.cast(card:) { _1.pay_mana(**cost) }
  end

  it "lets its controller pay for creature spells with any type of mana, until it leaves" do
    vizier = ResolvePermanent("Parsed Menagerie Vizier", owner: p1)
    cast_with_blue("Grizzly Bears", generic: { blue: 1 }, blue: 1)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")

    vizier.destroy!
    game.settle!

    expect { cast_with_blue("Grizzly Bears", generic: { blue: 1 }, blue: 1) }.to raise_error(Magic::Costs::Mana::CannotPay)
  end

  it "doesn't apply to noncreature spells" do
    ResolvePermanent("Parsed Menagerie Vizier", owner: p1)

    expect { cast_with_blue("Duress", blue: 1) }.to raise_error(Magic::Costs::Mana::CannotPay)
  end
end
