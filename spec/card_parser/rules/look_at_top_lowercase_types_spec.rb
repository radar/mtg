# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Look at the top N cards. You may reveal an <lowercase type> card from among them and put it into your hand." do
  include_context "two player game"

  let(:text) do
    "Parsed Historic Looker {2}{W}\nCreature — Human Scout\nWhen ~ enters, look at the top three cards of your library. You may reveal a historic card from among them and put it into your hand. Put the rest on the bottom of your library in a random order.\n2/2\n"
  end

  let(:enchantment_text) do
    "Parsed Relic Looker {2}{W}\nCreature — Human Scout\nWhen ~ enters, look at the top three cards of your library. You may reveal an artifact or enchantment card from among them and put it into your hand. Put the rest on the bottom of your library in a random order.\n2/2\n"
  end

  before do
    [[:ParsedHistoricLooker, text], [:ParsedRelicLooker, enchantment_text]].each do |const, source|
      next if Magic::Cards.const_defined?(const)

      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(source)))
    end
    go_to_main_phase!
  end

  def enter(name)
    ResolvePermanent(name, owner: p1)
    game.settle!
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    expect(Magic::CardParser::Coverage.check(enchantment_text)).to be_supported
  end

  it "offers only artifact, legendary or Saga cards for historic" do
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.library.add(Card("Glin The Mighty", owner: p1))
    p1.library.add(Card("Panharmonicon", owner: p1))
    enter("Parsed Historic Looker")

    expect(game.choices.first.choices.map(&:name)).to contain_exactly("Glóin the Mighty", "Panharmonicon")
  end

  it "offers artifact or enchantment cards for a lowercase type list" do
    p1.library.add(Card("Grizzly Bears", owner: p1))
    p1.library.add(Card("Sylvan Library", owner: p1))
    p1.library.add(Card("Panharmonicon", owner: p1))
    enter("Parsed Relic Looker")

    expect(game.choices.first.choices.map(&:name)).to contain_exactly("Sylvan Library", "Panharmonicon")
  end
end
